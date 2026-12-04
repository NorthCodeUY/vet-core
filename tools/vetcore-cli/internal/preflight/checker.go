
// tools/vetcore-cli/internal/preflight/checker.go 
	

// Package preflight implementa las validaciones de sanidad previas a la mutación del entorno.
package preflight

import (
	"context"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"time"
)

// regexSlug asegura únicamente minúsculas, números y guiones medios.
// Rechazamos guiones bajos '_' para prevenir fallos en resolución DNS y CORS de subdominios.
var regexSlug = regexp.MustCompile(`^[a-z0-9]+(?:-[a-z0-9]+)*$`)

// PreflightChecker encapsula la lógica de comprobación previa.
type PreflightChecker struct {
	rootDir string
}

// NewPreflightChecker construye una instancia con la ruta raíz del monorepositorio.
func NewPreflightChecker(rootDir string) *PreflightChecker {
	return &PreflightChecker{rootDir: rootDir}
}

// ValidateSlug comprueba si el slug ingresado cumple con las restricciones de nomenclatura.
func (c *PreflightChecker) ValidateSlug(slug string) error {
	if strings.TrimSpace(slug) == "" {
		return fmt.Errorf("el slug del cliente no puede estar vacío")
	}

	if strings.Contains(slug, "_") {
		return fmt.Errorf("el slug '%s' contiene guiones bajos (_); utiliza solo guiones medios (-) para compatibilidad DNS/CORS", slug)
	}

	if !regexSlug.MatchString(slug) {
		return fmt.Errorf("el slug '%s' es inválido: solo se permiten minúsculas, números y guiones medios (ej: 'mi-tienda')", slug)
	}

	return nil
}

// CheckConflicts verifica que no existan silos previos del cliente para evitar sobrescrituras accidentales.
func (c *PreflightChecker) CheckConflicts(slug string) error {
	clientDir := filepath.Join(c.rootDir, "clients", slug)
	if _, err := os.Stat(clientDir); err == nil {
		return fmt.Errorf("la carpeta de cliente ya existe: %s", clientDir)
	}

	envFile := filepath.Join(c.rootDir, "api-backend", fmt.Sprintf(".env.%s", slug))
	if _, err := os.Stat(envFile); err == nil {
		return fmt.Errorf("el archivo de entorno backend ya existe: %s", envFile)
	}

	return nil
}

// CheckDockerEnvironment valida que Docker esté activo, la red 'northcode-net' exista y 'vet_db_bel' esté Up.
// Utiliza context.WithTimeout para evitar que la CLI quede congelada si Docker no responde.
func (c *PreflightChecker) CheckDockerEnvironment(ctx context.Context) error {
	// 1. Validar red northcode-net
	ctxTimeout, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	cmdNet := exec.CommandContext(ctxTimeout, "docker", "network", "inspect", "northcode-net")
	if err := cmdNet.Run(); err != nil {
		return fmt.Errorf("la red Docker 'northcode-net' no existe. Créala con: docker network create northcode-net")
	}

	// 2. Validar que vet_db_bel esté corriendo
	cmdDB := exec.CommandContext(ctxTimeout, "docker", "inspect", "-f", "{{.State.Running}}", "vet_db_bel")
	output, err := cmdDB.Output()
	if err != nil {
		return fmt.Errorf("el contenedor PostgreSQL 'vet_db_bel' no fue encontrado en Docker: %w", err)
	}

	if strings.TrimSpace(string(output)) != "true" {
		return fmt.Errorf("el contenedor PostgreSQL 'vet_db_bel' existe pero NO está en ejecución (Status != Running)")
	}

	return nil
}