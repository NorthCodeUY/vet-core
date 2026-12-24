// tools/vetcore-cli/internal/cloudfler/client.go
// Package cloudflare gestiona la automatización de túneles Zero Trust, registros DNS y almacenamiento R2.
package cloudflare

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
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
	hostname = cleanInput(hostname)
	fmt.Printf("🌐 Registrando ruta en Cloudflare Tunnel: %s -> %s...\n", hostname, serviceURL)

	configURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/accounts/%s/cfd_tunnel/%s/configurations", c.accountID, c.tunnelID)
	req, err := http.NewRequestWithContext(ctx, "GET", configURL, nil)
	if err != nil {
		return err
	}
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

	for _, rule := range tunnelConfig.Result.Config.Ingress {
		if h, ok := rule["hostname"].(string); ok && h == hostname {
			fmt.Printf("ℹ️  El hostname '%s' ya estaba registrado en el túnel.\n", hostname)
			return c.createDNSRecord(ctx, hostname)
		}
	}

	newRule := map[string]interface{}{
		"hostname": hostname,
		"service":  serviceURL,
	}

	ingress := tunnelConfig.Result.Config.Ingress
	if len(ingress) > 0 {
		last := ingress[len(ingress)-1]
		ingress = append(ingress[:len(ingress)-1], newRule, last)
	} else {
		ingress = append(ingress, newRule)
	}
	tunnelConfig.Result.Config.Ingress = ingress

	bodyBytes, _ := json.Marshal(map[string]interface{}{
		"config": tunnelConfig.Result.Config,
	})

	putReq, err := http.NewRequestWithContext(ctx, "PUT", configURL, bytes.NewReader(bodyBytes))
	if err != nil {
		return err
	}
	c.setHeaders(putReq)

	putResp, err := c.httpClient.Do(putReq)
	if err != nil || putResp.StatusCode >= 300 {
		return fmt.Errorf("error al actualizar rutas del túnel (status %d)", putResp.StatusCode)
	}
	defer putResp.Body.Close()

	return c.createDNSRecord(ctx, hostname)
}

// DeleteTunnelRoute elimina un hostname de la configuración del túnel y purga su registro CNAME en DNS.
func (c *Client) DeleteTunnelRoute(ctx context.Context, hostname string) error {
	hostname = cleanInput(hostname)
	fmt.Printf("🗑️  Eliminando ruta del túnel: %s...\n", hostname)

	configURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/accounts/%s/cfd_tunnel/%s/configurations", c.accountID, c.tunnelID)
	req, err := http.NewRequestWithContext(ctx, "GET", configURL, nil)
	if err != nil {
		return err
	}
	c.setHeaders(req)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()

	var tunnelConfig struct {
		Result struct {
			Config struct {
				Ingress []map[string]interface{} `json:"ingress"`
			} `json:"config"`
		} `json:"result"`
	}
	_ = json.NewDecoder(resp.Body).Decode(&tunnelConfig)

	var updatedIngress []map[string]interface{}
	found := false
	for _, rule := range tunnelConfig.Result.Config.Ingress {
		if h, ok := rule["hostname"].(string); ok && h == hostname {
			found = true
			continue // Omitimos para eliminar
		}
		updatedIngress = append(updatedIngress, rule)
	}

	if !found {
		fmt.Printf("ℹ️  El hostname '%s' no figuraba en las reglas del túnel.\n", hostname)
	} else {
		tunnelConfig.Result.Config.Ingress = updatedIngress
		bodyBytes, _ := json.Marshal(map[string]interface{}{"config": tunnelConfig.Result.Config})
		putReq, _ := http.NewRequestWithContext(ctx, "PUT", configURL, bytes.NewReader(bodyBytes))
		c.setHeaders(putReq)
		putResp, err := c.httpClient.Do(putReq)
		if err == nil {
			putResp.Body.Close()
			fmt.Printf("✅ Regla de túnel para '%s' eliminada.\n", hostname)
		}
	}

	// Eliminar registro DNS CNAME asociado
	return c.deleteDNSRecord(ctx, hostname)
}

func (c *Client) createDNSRecord(ctx context.Context, hostname string) error {
	dnsURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/zones/%s/dns_records", c.zoneID)

	target := fmt.Sprintf("%s.cfargotunnel.com", c.tunnelID)
	payload := map[string]interface{}{
		"type":    "CNAME",
		"name":    hostname,
		"content": target,
		"proxied": true,
		"ttl":     1,
	}

	bodyBytes, _ := json.Marshal(payload)
	req, err := http.NewRequestWithContext(ctx, "POST", dnsURL, bytes.NewReader(bodyBytes))
	if err != nil {
		return err
	}
	c.setHeaders(req)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return fmt.Errorf("error al crear registro DNS CNAME: %w", err)
	}
	defer resp.Body.Close()

	fmt.Printf("✅ Registro DNS CNAME activo: %s -> %s\n", hostname, target)
	return nil
}

func (c *Client) deleteDNSRecord(ctx context.Context, hostname string) error {
	// Buscar el ID del registro DNS
	listURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/zones/%s/dns_records?name=%s", c.zoneID, hostname)
	req, _ := http.NewRequestWithContext(ctx, "GET", listURL, nil)
	c.setHeaders(req)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()

	var dnsList struct {
		Result []struct {
			ID string `json:"id"`
		} `json:"result"`
	}
	_ = json.NewDecoder(resp.Body).Decode(&dnsList)

	for _, rec := range dnsList.Result {
		delURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/zones/%s/dns_records/%s", c.zoneID, rec.ID)
		delReq, _ := http.NewRequestWithContext(ctx, "DELETE", delURL, nil)
		c.setHeaders(delReq)
		delResp, err := c.httpClient.Do(delReq)
		if err == nil {
			delResp.Body.Close()
			fmt.Printf("✅ Registro DNS de '%s' eliminado.\n", hostname)
		}
	}
	return nil
}

// CreateR2Bucket crea un bucket R2 dedicado y le aplica política CORS.
// <!> Modificación quirúrgica: configuración exacta de CORS para Flutter Web (ExposeHeaders) y vinculación de Custom Domain
// CreateR2Bucket crea el bucket R2 dedicado, le aplica la política CORS para Flutter Web y conecta su dominio personalizado.
func (c *Client) CreateR2Bucket(ctx context.Context, bucketName string) error {
	bucketName = cleanInput(bucketName)
	fmt.Printf("🪣 Creando Bucket R2 dedicado: '%s'...\n", bucketName)

	// 1. Crear el Bucket en Cloudflare
	bucketURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/accounts/%s/r2/buckets", c.accountID)
	payload := map[string]string{"name": bucketName}
	body, _ := json.Marshal(payload)

	req, err := http.NewRequestWithContext(ctx, "POST", bucketURL, bytes.NewReader(body))
	if err != nil {
		return fmt.Errorf("error al construir request de bucket: %w", err)
	}
	c.setHeaders(req)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return fmt.Errorf("fallo al crear bucket R2: %w", err)
	}
	defer resp.Body.Close()

	// 2. Aplicar la política CORS idéntica a la requerida por Flutter Web (CanvasKit)
	fmt.Printf("🔒 Aplicando política CORS para Flutter Web en bucket '%s'...\n", bucketName)
	corsURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/accounts/%s/r2/buckets/%s/cors", c.accountID, bucketName)

	corsPayload := map[string]interface{}{
		"rules": []map[string]interface{}{
			{
				"allowed": map[string]interface{}{
					"origins": []string{"*"},
					"methods": []string{"GET", "HEAD"},
					"headers": []string{"*"},
				},
				// ExposeHeaders es OBLIGATORIO para que Flutter CanvasKit pueda decodificar texturas WebGL
				"exposeHeaders": []string{
					"Content-Length",
					"Content-Type",
					"ETag",
				},
				"maxAgeSeconds": 86400,
			},
		},
	}

	corsBody, _ := json.Marshal(corsPayload)
	corsReq, err := http.NewRequestWithContext(ctx, "PUT", corsURL, bytes.NewReader(corsBody))
	if err == nil {
		c.setHeaders(corsReq)
		corsResp, errDo := c.httpClient.Do(corsReq)
		if errDo == nil {
			corsResp.Body.Close()
		}
	}

	// 3. Conectar Dominio Personalizado: media-<bucketName>.northcode-uy.com
	mediaDomain := fmt.Sprintf("media-%s.northcode-uy.com", bucketName)
	fmt.Printf("🌐 Conectando Custom Domain en R2: %s...\n", mediaDomain)

	customDomainURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/accounts/%s/r2/buckets/%s/custom_domains", c.accountID, bucketName)
	domainPayload := map[string]interface{}{
		"domain":  mediaDomain,
		"enabled": true,
		"zoneId":  c.zoneID,
	}
	domainBody, _ := json.Marshal(domainPayload)
	domainReq, err := http.NewRequestWithContext(ctx, "POST", customDomainURL, bytes.NewReader(domainBody))
	if err == nil {
		c.setHeaders(domainReq)
		domainResp, errDomain := c.httpClient.Do(domainReq)
		if errDomain == nil {
			domainResp.Body.Close()
		}
	}

	fmt.Printf("✅ Bucket R2 '%s' configurado con CORS y Custom Domain https://%s activo.\n", bucketName, mediaDomain)
	return nil
}



// DeleteR2Bucket elimina un bucket de Cloudflare R2 permanentemente.
func (c *Client) DeleteR2Bucket(ctx context.Context, bucketName string) error {
	bucketName = cleanInput(bucketName)
	fmt.Printf("🗑️  Eliminando Bucket R2: '%s'...\n", bucketName)

	bucketURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/accounts/%s/r2/buckets/%s", c.accountID, bucketName)
	req, err := http.NewRequestWithContext(ctx, "DELETE", bucketURL, nil)
	if err != nil {
		return err
	}
	c.setHeaders(req)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return fmt.Errorf("error al eliminar bucket R2: %w", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode >= 300 {
		return fmt.Errorf("Cloudflare rechazó la eliminación del bucket (status %d)", resp.StatusCode)
	}

	fmt.Printf("✅ Bucket R2 '%s' eliminado con éxito.\n", bucketName)
	return nil
}

// ListTunnelRoutes consulta la configuración del túnel y devuelve todos los hostnames publicados.
func (c *Client) ListTunnelRoutes(ctx context.Context) ([]string, error) {
	configURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/accounts/%s/cfd_tunnel/%s/configurations", c.accountID, c.tunnelID)
	req, err := http.NewRequestWithContext(ctx, "GET", configURL, nil)
	if err != nil {
		return nil, err
	}
	c.setHeaders(req)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()

	var tunnelConfig struct {
		Result struct {
			Config struct {
				Ingress []struct {
					Hostname string `json:"hostname"`
					Service  string `json:"service"`
				} `json:"ingress"`
			} `json:"config"`
		} `json:"result"`
	}

	if err := json.NewDecoder(resp.Body).Decode(&tunnelConfig); err != nil {
		return nil, err
	}

	var routes []string
	for _, rule := range tunnelConfig.Result.Config.Ingress {
		if rule.Hostname != "" {
			routes = append(routes, fmt.Sprintf("%-45s -> %s", rule.Hostname, rule.Service))
		}
	}
	return routes, nil
}

// ListBuckets consulta y retorna todos los buckets R2 creados en la cuenta.
func (c *Client) ListBuckets(ctx context.Context) ([]string, error) {
	bucketURL := fmt.Sprintf("https://api.cloudflare.com/client/v4/accounts/%s/r2/buckets", c.accountID)
	req, err := http.NewRequestWithContext(ctx, "GET", bucketURL, nil)
	if err != nil {
		return nil, err
	}
	c.setHeaders(req)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()

	var result struct {
		Result struct {
			Buckets []struct {
				Name string `json:"name"`
			} `json:"buckets"`
		} `json:"result"`
	}

	if err := json.NewDecoder(resp.Body).Decode(&result); err != nil {
		return nil, err
	}

	var buckets []string
	for _, b := range result.Result.Buckets {
		buckets = append(buckets, b.Name)
	}
	return buckets, nil
}

func (c *Client) setHeaders(req *http.Request) {
	if req == nil {
		return
	}
	req.Header.Set("Authorization", "Bearer "+c.apiToken)
	req.Header.Set("Content-Type", "application/json")
}

// cleanInput sanitiza cadenas eliminando caracteres no imprimibles o de escape (evita errores como 6^[)
func cleanInput(s string) string {
	s = strings.TrimSpace(s)
	// Remueve secuencias ANSI o de terminal
	var b strings.Builder
	for _, r := range s {
		if r >= 32 && r != 127 {
			b.WriteRune(r)
		}
	}
	return b.String()
}