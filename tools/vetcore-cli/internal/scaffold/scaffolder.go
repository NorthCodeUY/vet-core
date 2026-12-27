// tools/vetcore-cli/internal/scaffold/scaffolder.go
// Package scaffold clona la plantilla base y redacta las variables de entorno e información de contacto.
package scaffold

import (
	"fmt"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"strings"

	"vetcore-cli/internal/portscanner"
)

// FeatureFlags define los módulos visuales que estarán encendidos o apagados en la web.
type FeatureFlags struct {
	Customized      bool
	HasCart         bool
	HasProducts     bool
	HasServices     bool
	HasAppointments bool
	HasEmergencyBtn bool
	HasPortfolio    bool
	HasLocations    bool
	IsMaintenance   bool
}

// ContactInfo contiene los datos comerciales y horarios recolectados del cliente.
type ContactInfo struct {
	BusinessName      string
	Phone             string
	Instagram         string
	Facebook          string
	TikTok            string
	Address           string
	EmergencyPhone    string
	BankAccount       string
	WeekdaysSchedule  string // Horario de lunes a viernes
	SaturdaysSchedule string // Horario de sábados
	Features          FeatureFlags
}

// GlobalSecrets agrupa las credenciales maestras leídas del .env local de la CLI.
type GlobalSecrets struct {
	DBUser            string
	DBPassword        string
	AIKey             string
	R2AccountID       string
	R2EndpointURL     string
	R2AccessKeyID     string
	R2SecretAccessKey string
}

// Scaffolder gestiona los archivos de los tenants.
type Scaffolder struct {
	rootDir string
}

// NewScaffolder inicializa el scaffolder con la ruta raíz de vet-core.
func NewScaffolder(rootDir string) *Scaffolder {
	return &Scaffolder{rootDir: rootDir}
}

// ProvisionTenant clona clients/_template hacia clients/<slug>, inyecta secretos globales y genera su .env.
func (s *Scaffolder) ProvisionTenant(slug string, ports *portscanner.PortAllocation, secretKey string, isFullstack bool, contact ContactInfo, masterConfig GlobalSecrets, dryRun bool) error {
	templateDir := filepath.Join(s.rootDir, "clients", "_template")
	targetDir := filepath.Join(s.rootDir, "clients", slug)

	if dryRun {
		fmt.Printf("🔍 [DRY-RUN] Se clonaría %s -> %s\n", templateDir, targetDir)
		return nil
	}

	// 1. Clonar directorio plantilla
	fmt.Printf("📁 Clonando plantilla: clients/_template -> clients/%s...\n", slug)
	if err := s.copyDir(templateDir, targetDir); err != nil {
		return fmt.Errorf("fallo al clonar directorio: %w", err)
	}

	// 2. Eliminar .env.example de la carpeta del cliente (solo debe quedar el .env real)
	_ = os.Remove(filepath.Join(targetDir, ".env.example"))

	// 3. Generar el .env unificado dentro de clients/<slug>/.env
	if err := s.generateEnv(slug, ports, secretKey, isFullstack, masterConfig); err != nil {
		return fmt.Errorf("fallo al generar .env: %w", err)
	}

	// 4. Inyectar datos de contacto, horarios y feature flags en config.json
	_ = s.injectContactInfo(slug, contact)

	return nil
}
 

func (s *Scaffolder) generateEnv(slug string, ports *portscanner.PortAllocation, secretKey string, isFullstack bool, masterConfig GlobalSecrets) error {
	templateEnvPath := filepath.Join(s.rootDir, "clients", "_template", ".env.example")
	targetEnvPath := filepath.Join(s.rootDir, "clients", slug, ".env")

	content, err := os.ReadFile(templateEnvPath)
	if err != nil {
		templateEnvPath = filepath.Join(s.rootDir, "clients", "_template", ".env")
		content, err = os.ReadFile(templateEnvPath)
		if err != nil {
			return fmt.Errorf("no se encontró plantilla .env ni .env.example en clients/_template: %w", err)
		}
	}

	str := string(content)
	safeDB := strings.ReplaceAll(slug, "-", "_") + "_db"
	profile := "fullstack"
	if !isFullstack {
		profile = ""
	}

	allowedOrigins := fmt.Sprintf(
		"ALLOWED_ORIGINS=http://localhost:5173,http://127.0.0.1:5173,http://localhost:5050,http://127.0.0.1:5050,http://localhost:%d,http://localhost:%d,https://%s.northcode-uy.com,https://administracion-%s.northcode-uy.com",
		ports.FrontendPort, ports.AdminPort, slug, slug,
	)

	replacements := map[string]string{
		"TENANT_SLUG=template":                   fmt.Sprintf("TENANT_SLUG=%s", slug),
		"TENANT_ID=default":                      fmt.Sprintf("TENANT_ID=%s", slug),
		"PROJECT_NAME=\"Template API\"":          fmt.Sprintf("PROJECT_NAME=\"%s API\"", strings.Title(strings.ReplaceAll(slug, "-", " "))),
		"PROJECT_NAME=\"VetCore API\"":           fmt.Sprintf("PROJECT_NAME=\"%s API\"", strings.Title(strings.ReplaceAll(slug, "-", " "))),
		"COMPOSE_PROFILES=fullstack":             fmt.Sprintf("COMPOSE_PROFILES=%s", profile),
		"FRONTEND_PORT=8101":                     fmt.Sprintf("FRONTEND_PORT=%d", ports.FrontendPort),
		"ADMIN_PORT=8201":                        fmt.Sprintf("ADMIN_PORT=%d", ports.AdminPort),
		"DB_USER=postgres":                       fmt.Sprintf("DB_USER=%s", masterConfig.DBUser),
		"DB_PASSWORD=placeholder_db_pass":        fmt.Sprintf("DB_PASSWORD=%s", masterConfig.DBPassword),
		"DB_NAME=template_db":                    fmt.Sprintf("DB_NAME=%s", safeDB),
		"DOMAIN_NAME=template.northcode-uy.com":  fmt.Sprintf("DOMAIN_NAME=%s.northcode-uy.com", slug),
		"R2_ACCOUNT_ID=placeholder_r2_account":   fmt.Sprintf("R2_ACCOUNT_ID=%s", masterConfig.R2AccountID),
		"R2_ENDPOINT_URL=placeholder_endpoint":   fmt.Sprintf("R2_ENDPOINT_URL=%s", masterConfig.R2EndpointURL),
		"R2_BUCKET_NAME=template":                fmt.Sprintf("R2_BUCKET_NAME=%s", slug),
		"R2_BUCKET_NAME=vetcore-media":           fmt.Sprintf("R2_BUCKET_NAME=%s", slug),
		"R2_PUBLIC_URL=https://media-template.northcode-uy.com": fmt.Sprintf("R2_PUBLIC_URL=https://media-%s.northcode-uy.com", slug),
		"AI_API_KEY=placeholder_ai_key":          fmt.Sprintf("AI_API_KEY=%s", masterConfig.AIKey),
		"ALLOWED_ORIGINS=http://localhost:5173,http://127.0.0.1:5173,http://localhost:5050,http://127.0.0.1:5050,http://localhost:8101,http://localhost:8201,https://template.northcode-uy.com,https://administracion-template.northcode-uy.com": allowedOrigins,
		"R2_ACCESS_KEY_ID=placeholder_access_key":         fmt.Sprintf("R2_ACCESS_KEY_ID=%s", masterConfig.R2AccessKeyID),
		"R2_SECRET_ACCESS_KEY=placeholder_secret_key":     fmt.Sprintf("R2_SECRET_ACCESS_KEY=%s", masterConfig.R2SecretAccessKey),
	}

	for oldVal, newVal := range replacements {
		str = strings.ReplaceAll(str, oldVal, newVal)
	}

	if strings.Contains(str, "SECRET_KEY=") {
		lines := strings.Split(str, "\n")
		for i, line := range lines {
			if strings.HasPrefix(line, "SECRET_KEY=") {
				lines[i] = fmt.Sprintf("SECRET_KEY=%s", secretKey)
				break
			}
		}
		str = strings.Join(lines, "\n")
	}

	return os.WriteFile(targetEnvPath, []byte(str), 0600)
}

// injectContactInfo inyecta los datos de contacto, horarios y feature flags sin borrar comentarios //
func (s *Scaffolder) injectContactInfo(slug string, contact ContactInfo) error {
	configPath := filepath.Join(s.rootDir, "clients", slug, "config.json")
	content, err := os.ReadFile(configPath)
	if err != nil {
		return nil
	}

	str := string(content)

	// 1. Identidad básica
	str = replaceJSONString(str, "id", slug)
	if contact.BusinessName != "" {
		str = replaceJSONString(str, "business_name", contact.BusinessName)
	}

	// 2. Contacto
	if contact.Phone != "" {
		str = replaceJSONString(str, "admin_phone", contact.Phone)
	}
	if contact.Address != "" {
		str = replaceJSONString(str, "address", contact.Address)
	}

	// 3. Horarios
	if contact.WeekdaysSchedule != "" {
		str = replaceJSONString(str, "weekdays", contact.WeekdaysSchedule)
	}
	if contact.SaturdaysSchedule != "" {
		str = replaceJSONString(str, "saturdays", contact.SaturdaysSchedule)
	}

	// 4. Redes Sociales
	if contact.Instagram != "" {
		str = replaceJSONString(str, "instagram", contact.Instagram)
	}
	if contact.Facebook != "" {
		str = replaceJSONString(str, "facebook", contact.Facebook)
	}
	if contact.TikTok != "" {
		str = replaceJSONString(str, "tiktok", contact.TikTok)
	}

	// 5. Feature Flags (Interruptores de módulos)
	if contact.Features.Customized {
		str = replaceJSONBool(str, "has_cart", contact.Features.HasCart)
		str = replaceJSONBool(str, "has_products", contact.Features.HasProducts)
		str = replaceJSONBool(str, "has_services", contact.Features.HasServices)
		str = replaceJSONBool(str, "has_appointments", contact.Features.HasAppointments)
		str = replaceJSONBool(str, "has_emergency_button", contact.Features.HasEmergencyBtn)
		str = replaceJSONBool(str, "has_portfolio", contact.Features.HasPortfolio)
		str = replaceJSONBool(str, "has_locations", contact.Features.HasLocations)
		str = replaceJSONBool(str, "is_maintenance", contact.Features.IsMaintenance)
	}

	return os.WriteFile(configPath, []byte(str), 0644)
}

// replaceJSONString localiza una clave JSON y actualiza su valor textual sin alterar comentarios JSONC.
func replaceJSONString(source string, key string, newValue string) string {
	pattern := fmt.Sprintf(`("%s"\s*:\s*)"[^"]*"`, regexp.QuoteMeta(key))
	re := regexp.MustCompile(pattern)
	return re.ReplaceAllString(source, fmt.Sprintf(`${1}"%s"`, newValue))
}

// replaceJSONBool actualiza un valor booleano (true/false) en un archivo JSONC sin borrar comentarios.
func replaceJSONBool(source string, key string, newValue bool) string {
	pattern := fmt.Sprintf(`("%s"\s*:\s*)(true|false)`, regexp.QuoteMeta(key))
	re := regexp.MustCompile(pattern)
	return re.ReplaceAllString(source, fmt.Sprintf(`${1}%t`, newValue))
}

func (s *Scaffolder) copyDir(src string, dst string) error {
	info, err := os.Stat(src)
	if err != nil {
		return err
	}
	if !info.IsDir() {
		return fmt.Errorf("%s no es un directorio", src)
	}

	if err := os.MkdirAll(dst, 0755); err != nil {
		return err
	}

	entries, err := os.ReadDir(src)
	if err != nil {
		return err
	}

	for _, entry := range entries {
		srcPath := filepath.Join(src, entry.Name())
		dstPath := filepath.Join(dst, entry.Name())

		if entry.IsDir() {
			if err := s.copyDir(srcPath, dstPath); err != nil {
				return err
			}
		} else {
			if err := s.copyFile(srcPath, dstPath); err != nil {
				return err
			}
		}
	}
	_ = os.Chmod(dst, 0755)
	return nil
}

func (s *Scaffolder) copyFile(src string, dst string) error {
	in, err := os.Open(src)
	if err != nil {
		return err
	}
	defer in.Close()

	out, err := os.OpenFile(dst, os.O_CREATE|os.O_WRONLY|os.O_TRUNC, 0644)
	if err != nil {
		return err
	}
	defer out.Close()

	_, err = io.Copy(out, in)
	return err
}