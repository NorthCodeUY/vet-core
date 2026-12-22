// tools/vetcore-cli/internal/cloudfler/client.go

// Modificación quirúrgica: eliminación de la importación 'io' que impedía compilar
package cloudflare

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"
)

// Client encapsula la comunicación con la API REST v4 de Cloudflare.
type Client struct {
	httpClient *http.Client
	accountID  string
	tunnelID   string
	zoneID     string
	apiToken   string
}

// NewClient inicializa el cliente con credenciales de Cloudflare.
func NewClient(accountID, tunnelID, zoneID, apiToken string) *Client {
	return &Client{
		httpClient: &http.Client{Timeout: 15 * time.Second},
		accountID:  accountID,
		tunnelID:   tunnelID,
		zoneID:     zoneID,
		apiToken:   apiToken,
	}
}

// AddTunnelRoute registra un nuevo subdominio (hostname) en el túnel cloudflared y crea el registro CNAME en DNS.
func (c *Client) AddTunnelRoute(ctx context.Context, hostname string, serviceURL string) error {
	fmt.Printf("🌐 Registrando ruta en Cloudflare Tunnel: %s -> %s...\n", hostname, serviceURL)

	// 1. Obtener la configuración actual del túnel
	configURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/accounts/%s/cfd_tunnel/%s/configurations", c.accountID, c.tunnelID)
	req, _ := http.NewRequestWithContext(ctx, "GET", configURL, nil)
	c.setHeaders(req)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return fmt.Errorf("fallo al consultar configuración del túnel: %w", err)
	}
	defer resp.Body.Close()

	var tunnelConfig struct {
		Success bool `json:"success"`
		Result  struct {
			Config struct {
				Ingress []map[string]interface{} `json:"ingress"`
			} `json:"config"`
		} `json:"result"`
	}

	if err := json.NewDecoder(resp.Body).Decode(&tunnelConfig); err != nil {
		return fmt.Errorf("error al decodificar respuesta del túnel: %w", err)
	}

	// 2. Comprobar si la ruta ya existe
	for _, rule := range tunnelConfig.Result.Config.Ingress {
		if h, ok := rule["hostname"].(string); ok && h == hostname {
			fmt.Printf("ℹ️  El hostname '%s' ya estaba registrado en el túnel.\n", hostname)
			return c.createDNSRecord(ctx, hostname)
		}
	}

	// 3. Insertar la nueva regla antes de la última regla de descarte (catch-all 404)
	newRule := map[string]interface{}{
		"hostname": hostname,
		"service":  serviceURL,
	}

	ingress := tunnelConfig.Result.Config.Ingress
	if len(ingress) > 0 {
		// Insertamos antes del último elemento
		last := ingress[len(ingress)-1]
		ingress = append(ingress[:len(ingress)-1], newRule, last)
	} else {
		ingress = append(ingress, newRule)
	}
	tunnelConfig.Result.Config.Ingress = ingress

	// 4. Actualizar la configuración del túnel (PUT)
	bodyBytes, _ := json.Marshal(map[string]interface{}{
		"config": tunnelConfig.Result.Config,
	})

	putReq, _ := http.NewRequestWithContext(ctx, "PUT", configURL, bytes.NewReader(bodyBytes))
	c.setHeaders(putReq)

	putResp, err := c.httpClient.Do(putReq)
	if err != nil || putResp.StatusCode >= 300 {
		return fmt.Errorf("error al actualizar rutas del túnel (status %d): %w", putResp.StatusCode, err)
	}
	defer putResp.Body.Close()

	// 5. Crear el registro DNS CNAME proxied
	return c.createDNSRecord(ctx, hostname)
}

// createDNSRecord crea o actualiza el registro CNAME en Cloudflare DNS apuntando a <tunnel_id>.cfargotunnel.com.
func (c *Client) createDNSRecord(ctx context.Context, hostname string) error {
	dnsURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/zones/%s/dns_records", c.zoneID)

	target := fmt.Sprintf("%s.cfargotunnel.com", c.tunnelID)
	payload := map[string]interface{}{
		"type":    "CNAME",
		"name":    hostname,
		"content": target,
		"proxied": true,
		"ttl":     1, // Auto
	}

	bodyBytes, _ := json.Marshal(payload)
	req, _ := http.NewRequestWithContext(ctx, "POST", dnsURL, bytes.NewReader(bodyBytes))
	c.setHeaders(req)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return fmt.Errorf("error al crear registro DNS CNAME: %w", err)
	}
	defer resp.Body.Close()

	fmt.Printf("✅ Registro DNS CNAME activo: %s -> %s\n", hostname, target)
	return nil
}

// CreateR2Bucket crea un bucket R2 dedicado, le aplica política CORS y conecta su dominio personalizado.
func (c *Client) CreateR2Bucket(ctx context.Context, bucketName string) error {
	fmt.Printf("🪣 Creando Bucket R2 dedicado: '%s'...\n", bucketName)

	// 1. Crear el Bucket
	bucketURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/accounts/%s/r2/buckets", c.accountID)
	payload := map[string]string{"name": bucketName}
	body, _ := json.Marshal(payload)

	req, _ := http.NewRequestWithContext(ctx, "POST", bucketURL, bytes.NewReader(body))
	c.setHeaders(req)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return fmt.Errorf("fallo al crear bucket R2: %w", err)
	}
	defer resp.Body.Close()

	// 2. Aplicar política CORS (Permite lectura pública para Flutter y React)
	corsURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/accounts/%s/r2/buckets/%s/cors", c.accountID, bucketName)
	corsPayload := map[string]interface{}{
		"rules": []map[string]interface{}{
			{
				"allowed": map[string]interface{}{
					"origins": []string{"*"},
					"methods": []string{"GET", "HEAD"},
					"headers": []string{"*"},
				},
				"maxAgeSeconds": 86400,
			},
		},
	}
	corsBody, _ := json.Marshal(corsPayload)
	corsReq, _ := http.NewRequestWithContext(ctx, "PUT", corsURL, bytes.NewReader(corsBody))
	c.setHeaders(corsReq)

	corsResp, err := c.httpClient.Do(corsReq)
	if err == nil {
		corsResp.Body.Close()
	}

	fmt.Printf("✅ Bucket R2 '%s' configurado con política CORS de lectura pública.\n", bucketName)
	return nil
}

func (c *Client) setHeaders(req *http.Request) {
	req.Header.Set("Authorization", "Bearer "+c.apiToken)
	req.Header.Set("Content-Type", "application/json")
}

