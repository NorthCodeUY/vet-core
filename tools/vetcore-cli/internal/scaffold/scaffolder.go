// tools/vetcore-cli/internal/scaffold/scaffolder.go
// Package scaffold gestiona la clonación de plantillas, asignación de permisos y generación de archivos de configuración.
package scaffold

import (
	"encoding/json"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strings"
)

// Scaffolder es el encargado de materializar los silos de clientes en el sistema de archivos.
type Scaffolder struct {
	rootDir string
}

// NewScaffolder inicializa una nueva instancia con la ruta raíz del repositorio.
func NewScaffolder(rootDir string) *Scaffolder {
	return &Scaffolder{rootDir: rootDir}
}




// ProvisionClient clona la plantilla maestro en clients/<slug>, aplica permisos 755 y genera el .env correspondiente.
func (s *Scaffolder) ProvisionClient(slug string, secretKey string, hasBackend bool, dryRun bool) error {
	templateDir := filepath.Join(s.rootDir, "clients", "_template")
	targetDir := filepath.Join(s.rootDir, "clients", slug)

	if dryRun {
		fmt.Printf("🔍 [DRY-RUN] Se clonaría %s -> %s\n", templateDir, targetDir)
		if hasBackend {
			fmt.Printf("🔍 [DRY-RUN] Se generaría api-backend/.env.%s\n", slug)
		}
		return nil
	}

	// 1. Copiar recursivamente la carpeta plantilla hacia el nuevo silo (manteniendo tus comentarios intactos)
	fmt.Printf("📁 Clonando plantilla: clients/_template -> clients/%s...\n", slug)
	if err := s.copyDir(templateDir, targetDir); err != nil {
		return fmt.Errorf("fallo al clonar directorio del cliente: %w", err)
	}

	// 2. Generar api-backend/.env.<slug> si el cliente requiere backend
	if hasBackend {
		fmt.Printf("⚙️  Generando configuración de backend: api-backend/.env.%s...\n", slug)
		if err := s.generateBackendEnv(slug, secretKey); err != nil {
			return fmt.Errorf("fallo al generar archivo de entorno backend: %w", err)
		}
	}

	return nil
}


// copyDir copia una carpeta de forma recursiva aplicando permisos 0755 a directorios y 0644 a archivos.
func (s *Scaffolder) copyDir(src string, dst string) error {
	// Verificar que la plantilla exista y sea efectivamente un directorio
	info, err := os.Stat(src)
	if err != nil {
		return fmt.Errorf("la carpeta plantilla fuente no existe (%s): %w", src, err)
	}
	if !info.IsDir() {
		return fmt.Errorf("la ruta fuente %s no es un directorio", src)
	}

	// Crear el directorio destino con permisos 755
	if err := os.MkdirAll(dst, 0755); err != nil {
		return fmt.Errorf("no se pudo crear el directorio destino %s: %w", dst, err)
	}

	entries, err := os.ReadDir(src)
	if err != nil {
		return fmt.Errorf("error al leer contenido de %s: %w", src, err)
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

	// Asegurar permisos 755 finales en la carpeta creada
	_ = os.Chmod(dst, 0755)
	return nil
}

// copyFile copia un archivo individual asegurando permisos de lectura global para NGINX.
func (s *Scaffolder) copyFile(src string, dst string) error {
	sourceFile, err := os.Open(src)
	if err != nil {
		return err
	}
	defer sourceFile.Close() // defer garantiza el cierre del descriptor de archivo

	destFile, err := os.OpenFile(dst, os.O_CREATE|os.O_WRONLY|os.O_TRUNC, 0644)
	if err != nil {
		return err
	}
	defer destFile.Close()

	// io.Copy hace streaming directo de kernel a kernel, eficiente en memoria
	if _, err := io.Copy(destFile, sourceFile); err != nil {
		return err
	}

	return nil
}

// validateJSONFiles verifica sintácticamente config.json y config_admin.json para evitar errores en React y Flutter.
func (s *Scaffolder) validateJSONFiles(clientDir string) error {
	jsonFiles := []string{"config.json", "config_admin.json"}

	for _, filename := range jsonFiles {
		path := filepath.Join(clientDir, filename)
		data, err := os.ReadFile(path)
		if err != nil {
			// Si config_admin.json no existe es tolerable si es cliente standalone
			if os.IsNotExist(err) && filename == "config_admin.json" {
				continue
			}
			return fmt.Errorf("no se pudo leer %s: %w", filename, err)
		}

		// Validamos que sea JSON estricto intentando parsearlo a un mapa genérico
		var testMap map[string]interface{}
		if err := json.Unmarshal(data, &testMap); err != nil {
			return fmt.Errorf("el archivo %s contiene JSON inválido o comentarios (debe ser JSON estricto): %w", filename, err)
		}
	}

	return nil
}

// generateBackendEnv crea el archivo api-backend/.env.<slug> a partir de .env.example.
func (s *Scaffolder) generateBackendEnv(slug string, secretKey string) error {
	examplePath := filepath.Join(s.rootDir, "api-backend", ".env.example")
	targetEnvPath := filepath.Join(s.rootDir, "api-backend", fmt.Sprintf(".env.%s", slug))

	content, err := os.ReadFile(examplePath)
	if err != nil {
		return fmt.Errorf("no se encontró la plantilla .env.example en %s: %w", examplePath, err)
	}

	strContent := string(content)

	// Reemplazos de las variables clave del tenant
	replacements := map[string]string{
		"TENANT_ID=default":             fmt.Sprintf("TENANT_ID=%s", slug),
		"PROJECT_NAME=VetCore":          fmt.Sprintf("PROJECT_NAME=%s", strings.Title(slug)),
		"DB_NAME=vet_db":                fmt.Sprintf("DB_NAME=%s_db", slug),
		"R2_BUCKET_NAME=vetcore-media":  fmt.Sprintf("R2_BUCKET_NAME=%s", slug),
		"STOREFRONT_URL=http://localhost:5173": fmt.Sprintf("STOREFRONT_URL=https://%s.northcode-uy.com", slug),
		"R2_PUBLIC_URL=https://media.veterinaria-beltramelli.com": fmt.Sprintf("R2_PUBLIC_URL=https://media-%s.northcode-uy.com", slug),
	}

	for oldVal, newVal := range replacements {
		strContent = strings.ReplaceAll(strContent, oldVal, newVal)
	}

	// Reemplazar o inyectar SECRET_KEY única
	if strings.Contains(strContent, "SECRET_KEY=") {
		lines := strings.Split(strContent, "\n")
		for i, line := range lines {
			if strings.HasPrefix(line, "SECRET_KEY=") {
				lines[i] = fmt.Sprintf("SECRET_KEY=%s", secretKey)
				break
			}
		}
		strContent = strings.Join(lines, "\n")
	} else {
		strContent += fmt.Sprintf("\nSECRET_KEY=%s\n", secretKey)
	}

	// Escribir el nuevo archivo .env con permisos 0600 (solo lectura/escritura del propietario por seguridad)
	if err := os.WriteFile(targetEnvPath, []byte(strContent), 0600); err != nil {
		return fmt.Errorf("error al escribir %s: %w", targetEnvPath, err)
	}

	return nil
}