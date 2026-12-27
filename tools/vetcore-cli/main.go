// tools/vetcore-cli/main.go
// Package main es el punto de entrada con menú interactivo principal y sub-menú de Cloud.
package main

import (
	"bufio"
	"context"
	"flag"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"

	"vetcore-cli/internal/cloudflare"
	"vetcore-cli/internal/config"
	"vetcore-cli/internal/infra"
	"vetcore-cli/internal/npm"
	"vetcore-cli/internal/portscanner"
	"vetcore-cli/internal/preflight"
	"vetcore-cli/internal/scaffold"
	"vetcore-cli/internal/security"
	"vetcore-cli/internal/wizard"
)

var regexSlug = regexp.MustCompile(`^[a-z0-9]+(?:-[a-z0-9]+)*$`)

func main() {
	destroySlug := flag.String("destroy", "", "Slug del tenant a eliminar")
	flag.Parse()

	rootDir, cliDir := getPaths()
	localEnv, _ := config.LoadLocalEnv(cliDir)
	ctx := context.Background()
	dockerMgr := infra.NewDockerManager(rootDir)

	if *destroySlug != "" {
		executeDestroy(ctx, dockerMgr, *destroySlug, localEnv.DBUser, nil)
		return
	}

	activeTenants := getActiveTenants(rootDir)
	reader := bufio.NewReader(os.Stdin)

	for {
		fmt.Println("======================================================")
		fmt.Println("⚡ [NorthCode SaaS Platform Manager]")
		fmt.Println("======================================================")

		if len(activeTenants) > 0 {
			fmt.Println("🏢 Comercios Activos en clients/:")
			for _, tenant := range activeTenants {
				fmt.Printf("   • %s\n", tenant)
			}
		} else {
			fmt.Println("ℹ️  No hay comercios dados de alta aún.")
		}
		fmt.Println("------------------------------------------------------")
		fmt.Println("1. 🚀 Crear nuevo comercio (Local + Docker)")
		fmt.Println("2. ☁️  Gestor de Cloudflare & Cloud (Subdominios y R2)")
		fmt.Println("3. 🗑️  Eliminar comercio existente (Destroy)")
		fmt.Println("4. 🚪 Salir")
		fmt.Print("\nSelecciona una opción [1]: ")

		choice, _ := reader.ReadString('\n')
		choice = strings.TrimSpace(choice)

		switch choice {
		case "2":
			cloudSubMenu(ctx, reader, localEnv, activeTenants)

		case "3":
			slug := selectTenant(reader, activeTenants, "eliminar")
			if slug != "" {
				executeDestroy(ctx, dockerMgr, slug, localEnv.DBUser, activeTenants)
				activeTenants = getActiveTenants(rootDir) // Refrescar lista
			}

		case "4":
			fmt.Println("👋 ¡Hasta luego!")
			return

		default:
			executeCreate(ctx, rootDir, cliDir, localEnv, dockerMgr)
			activeTenants = getActiveTenants(rootDir)
		}
	}
}

// cloudSubMenu ofrece opciones granulares para administrar R2 y Subdominios de Túnel.
func cloudSubMenu(ctx context.Context, reader *bufio.Reader, cfg *config.CLIConfig, tenants []string) {
	if cfg.CFAPIToken == "" || cfg.CFTunnelID == "" {
		fmt.Println("❌ Faltan credenciales de Cloudflare en .env")
		return
	}

	cf := cloudflare.NewClient(cfg.R2AccountID, cfg.CFTunnelID, cfg.CFZoneID, cfg.CFAPIToken)

	for {
		fmt.Println("\n======================================================")
		fmt.Println("☁️  GESTOR DE CLOUD (Cloudflare & R2)")
		fmt.Println("======================================================")
		fmt.Println("1. 🪣 Crear Bucket R2")
		fmt.Println("2. 📋 Listar Buckets R2")
		fmt.Println("3. 🗑️  Eliminar Bucket R2")
		fmt.Println("4. 🌐 Crear Subdominio en Túnel y DNS")
		fmt.Println("5. 📋 Listar Subdominios del Túnel")
		fmt.Println("6. 🗑️  Eliminar Subdominio del Túnel")
		fmt.Println("7. ⬅️  Volver al menú principal")
		fmt.Print("\nSelecciona una opción: ")

		op, _ := reader.ReadString('\n')
		op = strings.TrimSpace(op)

		switch op {
		case "1": // Crear Bucket
			fmt.Print("Ingresa el nombre del bucket R2 a crear (ej: quimera-libros): ")
			name, _ := reader.ReadString('\n')
			name = strings.TrimSpace(name)
			if name != "" {
				_ = cf.CreateR2Bucket(ctx, name)
			}

		case "2": // Listar Buckets
			buckets, err := cf.ListBuckets(ctx)
			if err != nil {
				fmt.Printf("❌ Error: %v\n", err)
			} else {
				fmt.Println("\n🪣 Buckets R2 activos:")
				for _, b := range buckets {
					fmt.Printf("   • %s\n", b)
				}
			}

		case "3": // Eliminar Bucket
			fmt.Print("Ingresa el nombre exacto del bucket R2 a eliminar: ")
			name, _ := reader.ReadString('\n')
			name = strings.TrimSpace(name)
			if name != "" {
				fmt.Printf("⚠️  ¿Seguro de eliminar el bucket '%s' y sus archivos? [s/N]: ", name)
				confirm, _ := reader.ReadString('\n')
				if strings.TrimSpace(strings.ToLower(confirm)) == "s" {
					_ = cf.DeleteR2Bucket(ctx, name)
				}
			}

		case "4": // Crear Subdominio
			fmt.Println("\nOpciones de creación de subdominio:")
			fmt.Println("a) Vincular comercio existente (tienda + admin)")
			fmt.Println("b) Digitar subdominio personalizado a mano")
			fmt.Print("Elige [a/b]: ")
			mode, _ := reader.ReadString('\n')
			mode = strings.TrimSpace(strings.ToLower(mode))

			if mode == "b" {
				fmt.Print("Ingresa el subdominio completo (ej: mi-tienda.northcode-uy.com): ")
				host, _ := reader.ReadString('\n')
				host = strings.TrimSpace(host)
				if host != "" {
					_ = cf.AddTunnelRoute(ctx, host, "http://nginx-proxy:80")
				}
			} else {
				slug := selectTenant(reader, tenants, "vincular")
				if slug != "" {
					webDomain := fmt.Sprintf("%s.northcode-uy.com", slug)
					adminDomain := fmt.Sprintf("administracion-%s.northcode-uy.com", slug)
					_ = cf.AddTunnelRoute(ctx, webDomain, "http://nginx-proxy:80")
					_ = cf.AddTunnelRoute(ctx, adminDomain, "http://nginx-proxy:80")
				}
			}

		case "5": // Listar Subdominios
			routes, err := cf.ListTunnelRoutes(ctx)
			if err != nil {
				fmt.Printf("❌ Error: %v\n", err)
			} else {
				fmt.Println("\n🌐 Rutas activas en Cloudflare Tunnel:")
				for _, r := range routes {
					fmt.Printf("   • %s\n", r)
				}
			}

		case "6": // Eliminar Subdominio
			fmt.Print("Ingresa el subdominio exacto a eliminar (ej: 6orthcode-uy.com): ")
			host, _ := reader.ReadString('\n')
			host = strings.TrimSpace(host)
			if host != "" {
				fmt.Printf("⚠️  ¿Seguro de eliminar la ruta '%s'? [s/N]: ", host)
				confirm, _ := reader.ReadString('\n')
				if strings.TrimSpace(strings.ToLower(confirm)) == "s" {
					_ = cf.DeleteTunnelRoute(ctx, host)
				}
			}

		case "7":
			return
		}
	}
}

func executeCreate(ctx context.Context, rootDir string, cliDir string, localEnv *config.CLIConfig, dockerMgr *infra.DockerManager) {
	result, err := wizard.Run()
	if err != nil || !result.IsConfirmed {
		fmt.Println("🚫 Operación cancelada.")
		return
	}

	slug := result.Slug
	checker := preflight.NewPreflightChecker(rootDir)
	if err := checker.CheckConflicts(slug); err != nil {
		fmt.Printf("❌ Conflicto: %v\n", err)
		return
	}

	ports, err := portscanner.FindNextAvailablePort(rootDir)
	if err != nil {
		fmt.Printf("❌ Error en puertos: %v\n", err)
		return
	}

	secretKey, err := security.GenerateSecretKey()
	if err != nil {
		fmt.Printf("❌ Error criptográfico: %v\n", err)
		return
	}

	masterSecrets := scaffold.GlobalSecrets{
		DBUser:            localEnv.DBUser,
		DBPassword:        localEnv.DBPassword,
		AIKey:             localEnv.AIKey,
		R2AccountID:       localEnv.R2AccountID,
		R2EndpointURL:     localEnv.R2EndpointURL,
		R2AccessKeyID:     localEnv.R2AccessKeyID,
		R2SecretAccessKey: localEnv.R2SecretAccessKey,
	}

	isFullstack := (result.Mode == "fullstack")
	scaff := scaffold.NewScaffolder(rootDir)
	if err := scaff.ProvisionTenant(slug, ports, secretKey, isFullstack, result.Contact, masterSecrets, false); err != nil {
		fmt.Printf("❌ Error en scaffolding: %v\n", err)
		return
	}

	if isFullstack {
		_ = dockerMgr.CreateDatabaseIfNotExists(ctx, slug, localEnv.DBUser)
	}

	if err := dockerMgr.ExecuteDeploy(ctx, slug); err != nil {
		fmt.Printf("❌ Error al desplegar: %v\n", err)
		return
	}

	if isFullstack {
		_ = dockerMgr.CreateDefaultAdmin(ctx, slug)
	}

	// Preguntar explícitamente si desea registrar Cloudflare
	reader := bufio.NewReader(os.Stdin)
	fmt.Print("\n☁️  ¿Deseas registrar automáticamente el dominio en Cloudflare y Nginx ahora? [S/n]: ")
	ans, _ := reader.ReadString('\n')
	ans = strings.TrimSpace(strings.ToLower(ans))
	if ans == "" || ans == "s" || ans == "si" {
		configureCloudAuto(ctx, slug, isFullstack, localEnv)
	}

	fmt.Println("======================================================")
	fmt.Printf("✨ ¡Tenant '%s' aprovisionado con éxito!\n", slug)
	fmt.Println("======================================================")
}

func configureCloudAuto(ctx context.Context, slug string, isFullstack bool, cfg *config.CLIConfig) {
	webDomain := fmt.Sprintf("%s.northcode-uy.com", slug)
	adminDomain := fmt.Sprintf("administracion-%s.northcode-uy.com", slug)

	// 1. Cloudflare
	if cfg.CFAPIToken != "" && cfg.CFTunnelID != "" {
		cf := cloudflare.NewClient(cfg.R2AccountID, cfg.CFTunnelID, cfg.CFZoneID, cfg.CFAPIToken)
		if err := cf.AddTunnelRoute(ctx, webDomain, "http://nginx-proxy:80"); err != nil {
			fmt.Printf("❌ Error Cloudflare Web: %v\n", err)
		}

		if isFullstack {
			if err := cf.AddTunnelRoute(ctx, adminDomain, "http://nginx-proxy:80"); err != nil {
				fmt.Printf("❌ Error Cloudflare Admin: %v\n", err)
			}
			if err := cf.CreateR2Bucket(ctx, slug); err != nil {
				fmt.Printf("❌ Error R2 Bucket: %v\n", err)
			}
		}
	}

	// 2. Nginx Proxy Manager (Reportando error explícito si falla)
	if cfg.NPMBaseURL != "" && cfg.NPMEmail != "" {
		npmClient := npm.NewClient(cfg.NPMBaseURL, cfg.NPMEmail, cfg.NPMPassword)
		if err := npmClient.CreateProxyHost(ctx, webDomain, fmt.Sprintf("nc-web-%s", slug), 80); err != nil {
			fmt.Printf("❌ Error NPM Web: %v\n", err)
		}
		if isFullstack {
			if err := npmClient.CreateProxyHost(ctx, adminDomain, fmt.Sprintf("nc-admin-%s", slug), 80); err != nil {
				fmt.Printf("❌ Error NPM Admin: %v\n", err)
			}
		}
	}
}

func selectTenant(reader *bufio.Reader, tenants []string, action string) string {
	if len(tenants) == 0 {
		fmt.Printf("⚠️  No hay comercios activos para %s.\n", action)
		return ""
	}

	fmt.Printf("\n📋 Comercios disponibles para %s:\n", action)
	for i, t := range tenants {
		fmt.Printf("   [%d] %s\n", i+1, t)
	}
	fmt.Printf("\nIngresa el nombre o el número del comercio a %s: ", action)
	input, _ := reader.ReadString('\n')
	input = strings.TrimSpace(input)

	if idx, err := strconv.Atoi(input); err == nil && idx >= 1 && idx <= len(tenants) {
		return tenants[idx-1]
	}
	return input
}


// <!> Modificación quirúrgica: opción de purga automática de Cloudflare (Túnel, DNS, R2) y NPM dentro del flujo de Destroy
// executeDestroy gestiona la baja local y ofrece la eliminación opcional de todos los recursos en la nube.
func executeDestroy(ctx context.Context, dockerMgr *infra.DockerManager, slug string, dbUser string, tenants []string) {
	reader := bufio.NewReader(os.Stdin)

	// 1. Confirmación de seguridad local
	fmt.Printf("\n⚠️  ¿Estás SEGURO de eliminar permanentemente a '%s'? [s/N]: ", slug)
	confirm, _ := reader.ReadString('\n')
	confirm = strings.TrimSpace(strings.ToLower(confirm))

	if confirm != "s" && confirm != "si" {
		fmt.Println("🚫 Eliminación cancelada.")
		return
	}

	// 2. Preguntar si también se desean eliminar los recursos de la nube (Cloudflare + R2 + NPM)
	fmt.Printf("☁️  ¿Deseas eliminar también los subdominios de Cloudflare, DNS y el Bucket R2 de '%s'? [s/N]: ", slug)
	purgeCloud, _ := reader.ReadString('\n')
	purgeCloud = strings.TrimSpace(strings.ToLower(purgeCloud))

	_, cliDir := getPaths()
	localEnv, _ := config.LoadLocalEnv(cliDir)

	if purgeCloud == "s" || purgeCloud == "si" {
		webDomain := fmt.Sprintf("%s.northcode-uy.com", slug)
		adminDomain := fmt.Sprintf("administracion-%s.northcode-uy.com", slug)

		// A. Purgar Cloudflare (Túnel, DNS y Bucket R2)
		if localEnv.CFAPIToken != "" && localEnv.CFTunnelID != "" {
			cf := cloudflare.NewClient(localEnv.R2AccountID, localEnv.CFTunnelID, localEnv.CFZoneID, localEnv.CFAPIToken)
			_ = cf.DeleteTunnelRoute(ctx, webDomain)
			_ = cf.DeleteTunnelRoute(ctx, adminDomain)
			_ = cf.DeleteR2Bucket(ctx, slug)
		}

		// B. Purgar Nginx Proxy Manager
		if localEnv.NPMBaseURL != "" && localEnv.NPMEmail != "" {
			npmClient := npm.NewClient(localEnv.NPMBaseURL, localEnv.NPMEmail, localEnv.NPMPassword)
			_ = npmClient.DeleteProxyHost(ctx, webDomain)
			_ = npmClient.DeleteProxyHost(ctx, adminDomain)
		}
	}

	// 3. Destrucción local: contenedores Docker, base de datos PostgreSQL y carpeta de archivos
	if err := dockerMgr.DestroyTenant(ctx, slug, dbUser); err != nil {
		fmt.Printf("❌ Error al destruir tenant local: %v\n", err)
	}
}


func getActiveTenants(rootDir string) []string {
	clientsDir := filepath.Join(rootDir, "clients")
	entries, err := os.ReadDir(clientsDir)
	if err != nil {
		return nil
	}

	var tenants []string
	for _, entry := range entries {
		if entry.IsDir() && entry.Name() != "_template" && !strings.HasPrefix(entry.Name(), ".") {
			tenants = append(tenants, entry.Name())
		}
	}

	sort.Strings(tenants)
	return tenants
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