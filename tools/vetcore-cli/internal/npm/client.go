// tools/vetcore-cli/internal/npm/client.go
// <!> Modificación quirúrgica: agregado de DeleteProxyHost y diagnóstico de autenticación
package npm

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"
)

// Client interactúa con la API de Nginx Proxy Manager.
type Client struct {
	baseURL    string
	email      string
	password   string
	httpClient *http.Client
	token      string
}

// NewClient inicializa el cliente para NPM.
func NewClient(baseURL, email, password string) *Client {
	return &Client{
		baseURL:    baseURL,
		email:      email,
		password:   password,
		httpClient: &http.Client{Timeout: 10 * time.Second},
	}
}

// Authenticate obtiene el token JWT de administrador de NPM.
func (c *Client) Authenticate(ctx context.Context) error {
	loginURL := fmt.Sprintf("%s/api/tokens", c.baseURL)
	payload := map[string]string{
		"identity": c.email,
		"secret":   c.password,
	}
	body, _ := json.Marshal(payload)

	req, _ := http.NewRequestWithContext(ctx, "POST", loginURL, bytes.NewReader(body))
	req.Header.Set("Content-Type", "application/json")

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return fmt.Errorf("no se pudo conectar con NPM en %s: %w", c.baseURL, err)
	}
	defer resp.Body.Close()

	if resp.StatusCode == 400 || resp.StatusCode == 401 {
		return fmt.Errorf("credenciales de NPM rechazadas (usuario: '%s'). Revisa NPM_EMAIL y NPM_PASSWORD en .env", c.email)
	}

	var result struct {
		Token string `json:"token"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&result); err != nil || result.Token == "" {
		return fmt.Errorf("respuesta inválida de autenticación en NPM")
	}

	c.token = result.Token
	return nil
}

// CreateProxyHost crea una regla de proxy inversa hacia el contenedor Docker en northcode-net.
func (c *Client) CreateProxyHost(ctx context.Context, domainName, forwardHost string, forwardPort int) error {
	if c.token == "" {
		if err := c.Authenticate(ctx); err != nil {
			return err
		}
	}

	fmt.Printf("🔀 Registrando Proxy Host en NPM: %s -> %s:%d...\n", domainName, forwardHost, forwardPort)
	hostURL := fmt.Sprintf("%s/api/nginx/proxy-hosts", c.baseURL)

	payload := map[string]interface{}{
		"domain_names":            []string{domainName},
		"forward_scheme":          "http",
		"forward_host":            forwardHost,
		"forward_port":            forwardPort,
		"access_list_id":          "0",
		"certificate_id":          0,
		"block_exploits":          true,
		"allow_websocket_upgrade": true,
	}

	body, _ := json.Marshal(payload)
	req, _ := http.NewRequestWithContext(ctx, "POST", hostURL, bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+c.token)
	req.Header.Set("Content-Type", "application/json")

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return fmt.Errorf("error al enviar petición a NPM: %w", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode >= 300 {
		return fmt.Errorf("NPM rechazó la creación del host (status: %d)", resp.StatusCode)
	}

	fmt.Printf("✅ Proxy Host registrado en NPM para '%s'\n", domainName)
	return nil
}

// DeleteProxyHost busca y elimina el Proxy Host en NPM que coincida con el dominio.
func (c *Client) DeleteProxyHost(ctx context.Context, domainName string) error {
	if c.token == "" {
		if err := c.Authenticate(ctx); err != nil {
			return err
		}
	}

	// 1. Listar los proxy hosts para encontrar el ID del dominio
	listURL := fmt.Sprintf("%s/api/nginx/proxy-hosts", c.baseURL)
	req, _ := http.NewRequestWithContext(ctx, "GET", listURL, nil)
	req.Header.Set("Authorization", "Bearer "+c.token)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()

	var hosts []struct {
		ID          int      `json:"id"`
		DomainNames []string `json:"domain_names"`
	}
	_ = json.NewDecoder(resp.Body).Decode(&hosts)

	for _, h := range hosts {
		for _, d := range h.DomainNames {
			if d == domainName {
				fmt.Printf("🗑️  Eliminando Proxy Host en NPM para '%s' (ID: %d)...\n", domainName, h.ID)
				delURL := fmt.Sprintf("%s/api/nginx/proxy-hosts/%d", c.baseURL, h.ID)
				delReq, _ := http.NewRequestWithContext(ctx, "DELETE", delURL, nil)
				delReq.Header.Set("Authorization", "Bearer "+c.token)
				delResp, errDel := c.httpClient.Do(delReq)
				if errDel == nil {
					delResp.Body.Close()
					fmt.Printf("✅ Proxy Host de '%s' eliminado de NPM.\n", domainName)
				}
				return nil
			}
		}
	}
	return nil
}