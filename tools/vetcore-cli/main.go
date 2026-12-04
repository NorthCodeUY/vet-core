// tools/vetcore-cli/main.go:
// Package main es el punto de entrada para vetcore-cli.
package main

import (
	"context"
	"flag"
	"fmt"
	"os"
	"path/filepath"

	"vetcore-cli/internal/preflight"
	"vetcore-cli/internal/security"
)

// Config almacena los parámetros de ejecución provistos al CLI.
type Config struct {
	Slug        string
	HasBackend  bool
	HasAdmin    bool
	DryRun      bool
	ProjectRoot string
}

func main() {
	cfg := parseFlags()

	fmt.Println("🚀 [vetcore-cli] Iniciando aprovisionamiento...")
	fmt.Printf("📦 Tenant: %s (Backend: %t, Admin: %t, DryRun: %t)\n", cfg.Slug, cfg.HasBackend, cfg.HasAdmin, cfg.DryRun)

	checker := preflight.NewPreflightChecker(cfg.ProjectRoot)

	// 1. Validar formato del slug
	if err := checker.ValidateSlug(cfg.Slug); err != nil {
		fmt.Printf("❌ Error de validación: %v\n", err)
		os.Exit(1)
	}

	// 2. Verificar que no existan conflictos de archivos
	if err := checker.CheckConflicts(cfg.Slug); err != nil {
		fmt.Printf("❌ Conflicto detectado: %v\n", err)
		os.Exit(1)
	}

	// 3. Validar estado de la infraestructura Docker
	ctx := context.Background()
	if err := checker.CheckDockerEnvironment(ctx); err != nil {
		fmt.Printf("❌ Error de infraestructura: %v\n", err)
		os.Exit(1)
	}

	fmt.Println("✅ Validaciones de pre-vuelo completadas con éxito.")

	// Prueba de generación de clave segura
	secretKey, err := security.GenerateSecretKey()
	if err != nil {
		fmt.Printf("❌ Error criptográfico: %v\n", err)
		os.Exit(1)
	}
	fmt.Printf("🔑 Clave criptográfica para .env generada: %s...\n", secretKey[:8])

	// TODO: Los siguientes pasos implementarán el copiado de templates y el alta de base de datos
}

// parseFlags interpreta los argumentos pasados por consola.
func parseFlags() Config {
	slug := flag.String("slug", "", "Identificador único del comercio (solo minúsculas y guiones, ej: mi-tienda)")
	hasBackend := flag.Bool("backend", true, "Indica si se aprovisiona PostgreSQL, FastAPI y Cloudflare R2")
	hasAdmin := flag.Bool("admin", true, "Indica si se aprovisiona el contenedor para Portal Admin Flutter")
	dryRun := flag.Bool("dry-run", false, "Simula las operaciones sin aplicar cambios en disco ni en Docker")

	flag.Parse()

	if *slug == "" {
		fmt.Println("❌ Parámetro obligatorio faltante: --slug <cliente>")
		flag.Usage()
		os.Exit(1)
	}

	// Calculamos la raíz del proyecto asumiendo que el CLI se ejecuta desde la raíz o dentro de tools/
	wd, err := os.Getwd()
	if err != nil {
		fmt.Printf("❌ No se pudo determinar el directorio actual: %v\n", err)
		os.Exit(1)
	}

	// Si se ejecuta desde tools/vetcore-cli, subimos dos niveles
	rootDir := wd
	if filepath.Base(wd) == "vetcore-cli" {
		rootDir = filepath.Join(wd, "..", "..")
	}

	return Config{
		Slug:        *slug,
		HasBackend:  *hasBackend,
		HasAdmin:    *hasAdmin,
		DryRun:      *dryRun,
		ProjectRoot: rootDir,
	}
}