// tools/vetcore-cli/main.go
// Package main es el punto de entrada con gestión de nube automatizada (Cloudflare + NPM).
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
	fmt.Println("2. ☁️  Configurar Cloud en comercio existente (Cloudflare + R2 + NPM)")
	fmt.Println("3. 🗑️  Eliminar comercio existente (Destroy)")
	fmt.Println("4. 🚪 Salir")
	fmt.Print("\nSelecciona una opción [1]: ")

	choice, _ := reader.ReadString('\n')
	choice = strings.TrimSpace(choice)

	switch choice {
	case "2":
		slug := selectTenant(reader, activeTenants, "configurar en la nube")
		if slug != "" {
			configureCloud(ctx, slug, true, localEnv)
		}

	case "3":
		slug := selectTenant(reader, activeTenants, "eliminar")
		if slug != "" {
			executeDestroy(ctx, dockerMgr, slug, localEnv.DBUser, activeTenants)
		}

	case "4":
		fmt.Println("👋 ¡Hasta luego!")
		return

	default: // Opción 1: Crear
		executeCreate(ctx, rootDir, cliDir, localEnv, dockerMgr)
	}
}

// configureCloud automatiza Cloudflare Tunnel, registros DNS, Bucket R2 y Proxy Hosts en NPM.
func configureCloud(ctx context.Context, slug string, isFullstack bool, cfg *config.CLIConfig) {
	fmt.Println("\n======================================================")
	fmt.Printf("☁️  Aprovisionando Cloud Zero-Touch para '%s'...\n", slug)
	fmt.Println("======================================================")

	webDomain := fmt.Sprintf("%s.northcode-uy.com", slug)
	adminDomain := fmt.Sprintf("administracion-%s.northcode-uy.com", slug)

	// 1. Cloudflare (Túnel + DNS + R2)
	if cfg.CFAPIToken != "" && cfg.CFTunnelID != "" {
		cf := cloudflare.NewClient(cfg.R2AccountID, cfg.CFTunnelID, cfg.CFZoneID, cfg.CFAPIToken)

		// Rutas hacia el NGINX Proxy local
		_ = cf.AddTunnelRoute(ctx, webDomain, "http://nginx-proxy:80")
		if isFullstack {
			_ = cf.AddTunnelRoute(ctx, adminDomain, "http://nginx-proxy:80")
			_ = cf.CreateR2Bucket(ctx, slug)
		}
	} else {
		fmt.Println("⚠️  Aviso: Faltan credenciales de Cloudflare en .env, omitiendo.")
	}

	// 2. Nginx Proxy Manager (Proxy Hosts hacia los contenedores de northcode-net)
	if cfg.NPMBaseURL != "" && cfg.NPMEmail != "" {
		npmClient := npm.NewClient(cfg.NPMBaseURL, cfg.NPMEmail, cfg.NPMPassword)
		webContainer := fmt.Sprintf("nc-web-%s", slug)
		adminContainer := fmt.Sprintf("nc-admin-%s", slug)

		_ = npmClient.CreateProxyHost(ctx, webDomain, webContainer, 80)
		if isFullstack {
			_ = npmClient.CreateProxyHost(ctx, adminDomain, adminContainer, 80)
		}
	} else {
		fmt.Println("⚠️  Aviso: Faltan credenciales de NPM en .env, omitiendo.")
	}

	fmt.Printf("\n✨ ¡Cloud configurada con éxito para %s!\n", slug)
	fmt.Printf("🌐 Web Pública:     https://%s\n", webDomain)
	if isFullstack {
		fmt.Printf("📱 Portal Admin:    https://%s\n", adminDomain)
		fmt.Printf("🪣 Bucket R2:       media-%s.northcode-uy.com\n", slug)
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

func executeDestroy(ctx context.Context, dockerMgr *infra.DockerManager, slug string, dbUser string, tenants []string) {
	reader := bufio.NewReader(os.Stdin)
	fmt.Printf("\n⚠️  ¿Estás SEGURO de eliminar permanentemente a '%s'? [s/N]: ", slug)
	confirm, _ := reader.ReadString('\n')
	confirm = strings.TrimSpace(strings.ToLower(confirm))

	if confirm != "s" && confirm != "si" {
		fmt.Println("🚫 Eliminación cancelada.")
		return
	}

	if err := dockerMgr.DestroyTenant(ctx, slug, dbUser); err != nil {
		fmt.Printf("❌ Error al destruir tenant: %v\n", err)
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
		DBUser:        localEnv.DBUser,
		DBPassword:    localEnv.DBPassword,
		AIKey:         localEnv.AIKey,
		R2AccountID:   localEnv.R2AccountID,
		R2EndpointURL: localEnv.R2EndpointURL,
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

	// Pregunta si desea configurar la nube de una vez
	reader := bufio.NewReader(os.Stdin)
	fmt.Print("\n☁️  ¿Deseas registrar automáticamente los dominios en Cloudflare y Nginx Proxy Manager ahora? [S/n]: ")
	ans, _ := reader.ReadString('\n')
	ans = strings.TrimSpace(strings.ToLower(ans))
	if ans == "" || ans == "s" || ans == "si" {
		configureCloud(ctx, slug, isFullstack, localEnv)
	}

	fmt.Println("======================================================")
	fmt.Printf("✨ ¡Tenant '%s' aprovisionado con éxito!\n", slug)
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