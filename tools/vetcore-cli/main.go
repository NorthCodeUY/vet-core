// Package main es el punto de entrada para vetcore-cli.
package main

import (
	"context"
	"flag"
	"fmt"
	"os"
	"path/filepath"

	"vetcore-cli/internal/config"
	"vetcore-cli/internal/infra"
	"vetcore-cli/internal/preflight"
	"vetcore-cli/internal/scaffold"
	"vetcore-cli/internal/security"
)

// Config almacena los parámetros de ejecución provistos al CLI.
type Config struct {
	Slug        string
	HasBackend  bool
	HasAdmin    bool
	DryRun      bool
	ProjectRoot string
	CLIRoot     string
}

func main() {
	cfg := parseFlags()

	// 1. Cargar configuración local de tools/vetcore-cli/.env
	localEnv, err := config.LoadLocalEnv(cfg.CLIRoot)
	if err != nil {
		fmt.Printf("⚠️  Aviso: No se pudo leer .env local, usando valores por defecto: %v\n", err)
	}

	fmt.Println("🚀 [vetcore-cli] Iniciando aprovisionamiento...")
	fmt.Printf("📦 Tenant: %s (DB User: %s, Container: %s)\n", cfg.Slug, localEnv.DBUser, localEnv.DBContainer)

	checker := preflight.NewPreflightChecker(cfg.ProjectRoot)

	// 2. Validaciones de pre-vuelo
	if err := checker.ValidateSlug(cfg.Slug); err != nil {
		fmt.Printf("❌ Error de validación: %v\n", err)
		os.Exit(1)
	}

	if err := checker.CheckConflicts(cfg.Slug); err != nil {
		fmt.Printf("❌ Conflicto detectado: %v\n", err)
		os.Exit(1)
	}

	ctx := context.Background()
	if err := checker.CheckDockerEnvironment(ctx); err != nil {
		fmt.Printf("❌ Error de infraestructura: %v\n", err)
		os.Exit(1)
	}

	// 3. Generación de clave criptográfica única
	secretKey, err := security.GenerateSecretKey()
	if err != nil {
		fmt.Printf("❌ Error criptográfico: %v\n", err)
		os.Exit(1)
	}

	// 4. Scaffolding (copia de plantilla y generación de .env.<slug>)
	scaffolder := scaffold.NewScaffolder(cfg.ProjectRoot)
	if err := scaffolder.ProvisionClient(cfg.Slug, secretKey, cfg.HasBackend, cfg.DryRun); err != nil {
		fmt.Printf("❌ Error durante scaffolding: %v\n", err)
		os.Exit(1)
	}

	// 5. Infraestructura: Base de datos, docker-compose y seeds
	if cfg.HasBackend && !cfg.DryRun {
		dockerMgr := infra.NewDockerManager(cfg.ProjectRoot)

		// Usamos el usuario cargado desde tools/vetcore-cli/.env
		if err := dockerMgr.CreateDatabaseIfNotExists(ctx, cfg.Slug, localEnv.DBUser); err != nil {
			fmt.Printf("❌ Error al crear BD: %v\n", err)
			os.Exit(1)
		}

		if err := dockerMgr.EnsureStaticDir(cfg.Slug); err != nil {
			fmt.Printf("❌ Error en carpetas estáticas: %v\n", err)
			os.Exit(1)
		}

		if err := dockerMgr.AppendBackendService(cfg.Slug); err != nil {
			fmt.Printf("❌ Error al actualizar docker-compose: %v\n", err)
			os.Exit(1)
		}

		if err := dockerMgr.UpBackendService(ctx, cfg.Slug); err != nil {
			fmt.Printf("❌ Error al levantar contenedor backend: %v\n", err)
			os.Exit(1)
		}

		if err := dockerMgr.RunInitialSeeds(ctx, cfg.Slug); err != nil {
			fmt.Printf("❌ Error al ejecutar seeds: %v\n", err)
			os.Exit(1)
		}
	}

	fmt.Printf("\n✨ ¡Aprovisionamiento completo de '%s' finalizado con éxito!\n", cfg.Slug)
}

// parseFlags interpreta los argumentos pasados por consola.
func parseFlags() Config {
	slug := flag.String("slug", "", "Identificador único del comercio (ej: mi-tienda)")
	hasBackend := flag.Bool("backend", true, "Aprovisiona base de datos y backend FastAPI")
	hasAdmin := flag.Bool("admin", true, "Aprovisiona portal administrativo")
	dryRun := flag.Bool("dry-run", false, "Simulación sin aplicar cambios")

	flag.Parse()

	if *slug == "" {
		fmt.Println("❌ Parámetro obligatorio faltante: --slug <cliente>")
		flag.Usage()
		os.Exit(1)
	}

	wd, err := os.Getwd()
	if err != nil {
		fmt.Printf("❌ Error al obtener directorio de trabajo: %v\n", err)
		os.Exit(1)
	}

	rootDir := wd
	cliDir := wd
	if filepath.Base(wd) == "vetcore-cli" {
		rootDir = filepath.Join(wd, "..", "..")
	} else {
		cliDir = filepath.Join(wd, "tools", "vetcore-cli")
	}

	return Config{
		Slug:        *slug,
		HasBackend:  *hasBackend,
		HasAdmin:    *hasAdmin,
		DryRun:      *dryRun,
		ProjectRoot: rootDir,
		CLIRoot:     cliDir,
	}
}