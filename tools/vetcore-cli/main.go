// tools/vetcore-cli/main.go
// Package main inicializa el comando de aprovisionamiento de tenants para NorthCode.
package main

import (
	"context"
	"flag"
	"fmt"
	"os"
	"path/filepath"
	"regexp"

	"vetcore-cli/internal/config"
	"vetcore-cli/internal/infra"
	"vetcore-cli/internal/portscanner"
	"vetcore-cli/internal/preflight"
	"vetcore-cli/internal/scaffold"
	"vetcore-cli/internal/security"
	"vetcore-cli/internal/wizard"
)

var regexSlug = regexp.MustCompile(`^[a-z0-9]+(?:-[a-z0-9]+)*$`)

func main() {
	slugFlag := flag.String("slug", "", "Identificador único del tenant (ej: quimera-libros)")
	modeFlag := flag.String("mode", "fullstack", "Modo: 'fullstack' o 'standalone'")
	dryRun := flag.Bool("dry-run", false, "Simulación sin aplicar cambios")

	// Flags directos opcionales
	nameFlag := flag.String("name", "", "Nombre comercial")
	phoneFlag := flag.String("phone", "", "Teléfono / WhatsApp")
	addressFlag := flag.String("address", "", "Dirección física")
	igFlag := flag.String("instagram", "", "Instagram")
	fbFlag := flag.String("facebook", "", "Facebook")
	tiktokFlag := flag.String("tiktok", "", "TikTok")
	bankFlag := flag.String("bank-account", "", "Cuenta bancaria")

	flag.Parse()

	var slug string
	var mode string
	var contact scaffold.ContactInfo

	// Si no se pasó --slug por flag, abrimos el Asistente Interactivo
	if *slugFlag == "" {
		result, err := wizard.Run()
		if err != nil {
			fmt.Printf("❌ Error en asistente interactivo: %v\n", err)
			os.Exit(1)
		}
		if !result.IsConfirmed {
			fmt.Println("🚫 Operación cancelada por el usuario.")
			os.Exit(0)
		}

		slug = result.Slug
		mode = result.Mode
		contact = result.Contact
	} else {
		slug = *slugFlag
		mode = *modeFlag
		contact = scaffold.ContactInfo{
			BusinessName: *nameFlag,
			Phone:        *phoneFlag,
			Address:      *addressFlag,
			Instagram:    *igFlag,
			Facebook:     *fbFlag,
			TikTok:       *tiktokFlag,
			BankAccount:  *bankFlag,
		}
	}

	// Validar formato del slug
	if !regexSlug.MatchString(slug) {
		fmt.Printf("❌ El slug '%s' es inválido: solo minúsculas, números y guiones medios (-).\n", slug)
		os.Exit(1)
	}

	rootDir, cliDir := getPaths()

	// 1. Cargar credenciales privadas locales
	localEnv, err := config.LoadLocalEnv(cliDir)
	if err != nil {
		fmt.Printf("⚠️  Aviso al leer .env local: %v\n", err)
	}

	fmt.Println("======================================================")
	fmt.Printf("🚀 [vetcore-cli] Aprovisionando Tenant: %s (Modo: %s)\n", slug, mode)
	fmt.Println("======================================================")

	checker := preflight.NewPreflightChecker(rootDir)

	// 2. Preflight checks
	if err := checker.CheckConflicts(slug); err != nil {
		fmt.Printf("❌ Conflicto: %v\n", err)
		os.Exit(1)
	}

	ctx := context.Background()
	if err := checker.CheckDockerEnvironment(ctx); err != nil {
		fmt.Printf("❌ Infraestructura: %v\n", err)
		os.Exit(1)
	}

	// 3. Autodetección de puertos libres
	ports, err := portscanner.FindNextAvailablePort(rootDir)
	if err != nil {
		fmt.Printf("❌ Error al escanear puertos: %v\n", err)
		os.Exit(1)
	}
	fmt.Printf("🌐 Puertos asignados: Frontend: %d | Admin: %d (Slot N=%d)\n", ports.FrontendPort, ports.AdminPort, ports.N)

	// 4. Clave de seguridad criptográfica única
	secretKey, err := security.GenerateSecretKey()
	if err != nil {
		fmt.Printf("❌ Error criptográfico: %v\n", err)
		os.Exit(1)
	}

	// 5. Scaffolding (Clonado + .env unificado + Contactos y Redes)
	isFullstack := (mode == "fullstack")
	scaff := scaffold.NewScaffolder(rootDir)

	masterSecrets := scaffold.GlobalSecrets{
		DBUser:        localEnv.DBUser,
		DBPassword:    localEnv.DBPassword,
		AIKey:         localEnv.AIKey,
		R2AccountID:   localEnv.R2AccountID,
		R2EndpointURL: localEnv.R2EndpointURL,
	}

	if err := scaff.ProvisionTenant(slug, ports, secretKey, isFullstack, contact, masterSecrets, *dryRun); err != nil {
		fmt.Printf("❌ Error en scaffolding: %v\n", err)
		os.Exit(1)
	}

	// 6. Despliegue de Infraestructura
	if !*dryRun {
		dockerMgr := infra.NewDockerManager(rootDir)

		if isFullstack {
			if err := dockerMgr.CreateDatabaseIfNotExists(ctx, slug, localEnv.DBUser); err != nil {
				fmt.Printf("❌ Error en PostgreSQL: %v\n", err)
				os.Exit(1)
			}
		}

		if err := dockerMgr.ExecuteDeploy(ctx, slug); err != nil {
			fmt.Printf("❌ Error al desplegar: %v\n", err)
			os.Exit(1)
		}

		if isFullstack {
			if err := dockerMgr.CreateDefaultAdmin(ctx, slug); err != nil {
				fmt.Printf("⚠️  Aviso con superusuario: %v\n", err)
			}
		}
	}

	fmt.Println("======================================================")
	fmt.Printf("✨ ¡Tenant '%s' aprovisionado y operativo con éxito!\n", slug)
	fmt.Printf("🌐 Tienda Web:    http://localhost:%d\n", ports.FrontendPort)
	if isFullstack {
		fmt.Printf("📱 Portal Admin:  http://localhost:%d\n", ports.AdminPort)
		fmt.Printf("🔑 Credenciales:  admin@%s.com / 654321\n", slug)
	}
	fmt.Println("======================================================")
}

func getPaths() (string, string) {
	wd, err := os.Getwd()
	if err != nil {
		return "../..", "."
	}
	rootDir := wd
	cliDir := wd
	if filepath.Base(wd) == "vetcore-cli" {
		rootDir = filepath.Join(wd, "..", "..")
	} else {
		cliDir = filepath.Join(wd, "tools", "vetcore-cli")
	}
	return rootDir, cliDir
}