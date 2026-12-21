// tools/vetcore-cli/main.go
// Package main es el punto de entrada de vetcore-cli.
// Actúa como el orquestador principal (CLI Controller) conectando el menú interactivo,
// las comprobaciones de infraestructura, el scaffolding de archivos y el despliegue Docker.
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

	"vetcore-cli/internal/config"
	"vetcore-cli/internal/infra"
	"vetcore-cli/internal/portscanner"
	"vetcore-cli/internal/preflight"
	"vetcore-cli/internal/scaffold"
	"vetcore-cli/internal/security"
	"vetcore-cli/internal/wizard"
)

// regexSlug asegura que el identificador del tenant contenga únicamente minúsculas,
// números y guiones medios para prevenir fallos en subdominios DNS y cabeceras CORS.
var regexSlug = regexp.MustCompile(`^[a-z0-9]+(?:-[a-z0-9]+)*$`)

func main() {
	// Flag para permitir eliminación directa no interactiva (útil en scripts CI/CD)
	destroySlug := flag.String("destroy", "", "Slug del tenant a eliminar (ej: --destroy quimera-libros)")
	flag.Parse()

	// 1. Detección dinámica de rutas del proyecto
	rootDir, cliDir := getPaths()

	// 2. Carga de variables de entorno maestras (.env local de la CLI)
	localEnv, _ := config.LoadLocalEnv(cliDir)
	ctx := context.Background()
	dockerMgr := infra.NewDockerManager(rootDir)

	// Ejecución por bandera directa: si se pasó --destroy <slug> en la terminal
	if *destroySlug != "" {
		executeDestroy(ctx, dockerMgr, *destroySlug, localEnv.DBUser, nil)
		return
	}

	// 3. Inspección del sistema de archivos para listar comercios activos
	activeTenants := getActiveTenants(rootDir)

	// 4. Renderizado del Menú Principal
	reader := bufio.NewReader(os.Stdin)
	fmt.Println("======================================================")
	fmt.Println("⚡ [NorthCode SaaS Platform Manager]")
	fmt.Println("======================================================")

	if len(activeTenants) > 0 {
		fmt.Println("🏢 Comercios Activos en el Sistema (clients/):")
		for _, tenant := range activeTenants {
			fmt.Printf("   • %s\n", tenant)
		}
	} else {
		fmt.Println("ℹ️  No hay comercios dados de alta aún.")
	}
	fmt.Println("------------------------------------------------------")
	fmt.Println("1. 🚀 Crear nuevo comercio (Tenant)")
	fmt.Println("2. 🗑️  Eliminar comercio existente (Destroy)")
	fmt.Println("3. 🚪 Salir")
	fmt.Print("\nSelecciona una opción [1]: ")

	choice, _ := reader.ReadString('\n')
	choice = strings.TrimSpace(choice)

	// 5. Enrutamiento de la opción seleccionada
	switch choice {
	case "2":
		executeDestroy(ctx, dockerMgr, "", localEnv.DBUser, activeTenants)

	case "3":
		fmt.Println("👋 ¡Hasta luego!")
		return

	default: // Opción 1: Crear nuevo comercio (por defecto al dar ENTER)
		executeCreate(ctx, rootDir, cliDir, localEnv, dockerMgr)
	}
}

// executeCreate coordina el flujo completo de alta: wizard interactivo,
// chequeos de pre-vuelo, asignación de puertos, generación de secretos,
// clonación de plantillas y despliegue del stack Docker.
func executeCreate(ctx context.Context, rootDir string, cliDir string, localEnv *config.CLIConfig, dockerMgr *infra.DockerManager) {
	// 1. Recolección interactiva de datos (Slug, Nombre, Redes, Dirección)
	result, err := wizard.Run()
	if err != nil || !result.IsConfirmed {
		fmt.Println("🚫 Operación cancelada por el usuario.")
		return
	}

	slug := result.Slug

	// 2. Validación de nomenclatura segura
	if !regexSlug.MatchString(slug) {
		fmt.Printf("❌ El slug '%s' es inválido: solo minúsculas y guiones medios (-).\n", slug)
		return
	}

	// 3. Chequeo de colisiones en disco
	checker := preflight.NewPreflightChecker(rootDir)
	if err := checker.CheckConflicts(slug); err != nil {
		fmt.Printf("❌ Conflicto detectado: %v\n", err)
		return
	}

	// 4. Verificación de salud del entorno Docker
	if err := checker.CheckDockerEnvironment(ctx); err != nil {
		fmt.Printf("❌ Infraestructura Docker no disponible: %v\n", err)
		return
	}

	// 5. Detección automática del siguiente slot de puertos libres (8100+N y 8200+N)
	ports, err := portscanner.FindNextAvailablePort(rootDir)
	if err != nil {
		fmt.Printf("❌ Error al escanear puertos: %v\n", err)
		return
	}

	// 6. Generación de clave criptográfica segura única de 64 caracteres hex
	secretKey, err := security.GenerateSecretKey()
	if err != nil {
		fmt.Printf("❌ Error al generar SECRET_KEY: %v\n", err)
		return
	}

	// 7. Preparación de secretos globales para inyección
	masterSecrets := scaffold.GlobalSecrets{
		DBUser:        localEnv.DBUser,
		DBPassword:    localEnv.DBPassword,
		AIKey:         localEnv.AIKey,
		R2AccountID:   localEnv.R2AccountID,
		R2EndpointURL: localEnv.R2EndpointURL,
	}

	// 8. Clonado de plantilla y generación de clients/<slug>/.env y config.json
	isFullstack := (result.Mode == "fullstack")
	scaff := scaffold.NewScaffolder(rootDir)
	if err := scaff.ProvisionTenant(slug, ports, secretKey, isFullstack, result.Contact, masterSecrets, false); err != nil {
		fmt.Printf("❌ Error en scaffolding de archivos: %v\n", err)
		return
	}

	// 9. Creación de la base de datos PostgreSQL física si el modo incluye backend
	if isFullstack {
		if err := dockerMgr.CreateDatabaseIfNotExists(ctx, slug, localEnv.DBUser); err != nil {
			fmt.Printf("❌ Error en PostgreSQL: %v\n", err)
			return
		}
	}

	// 10. Despliegue modular de los contenedores Docker mediante deploy.sh
	if err := dockerMgr.ExecuteDeploy(ctx, slug); err != nil {
		fmt.Printf("❌ Error al desplegar contenedores: %v\n", err)
		return
	}

	// 11. Creación del superusuario inicial en el backend (admin@<slug>.com / 654321)
	if isFullstack {
		_ = dockerMgr.CreateDefaultAdmin(ctx, slug)
	}

	// 12. Resumen final de entrega
	fmt.Println("======================================================")
	fmt.Printf("✨ ¡Tenant '%s' aprovisionado y operativo con éxito!\n", slug)
	fmt.Printf("🌐 Tienda Web:    http://localhost:%d\n", ports.FrontendPort)
	if isFullstack {
		fmt.Printf("📱 Portal Admin:  http://localhost:%d\n", ports.AdminPort)
		fmt.Printf("🔑 Credenciales:  admin@%s.com / 654321\n", slug)
	}
	fmt.Println("======================================================")
}

// executeDestroy gestiona la baja limpia de un tenant: detiene los contenedores Docker,
// purga la base de datos física en PostgreSQL y elimina el directorio clients/<slug>.
func executeDestroy(ctx context.Context, dockerMgr *infra.DockerManager, slug string, dbUser string, tenants []string) {
	reader := bufio.NewReader(os.Stdin)

	// Si no se pasó un slug directamente, mostrar selector asistido
	if slug == "" {
		if len(tenants) == 0 {
			fmt.Println("⚠️  No hay comercios activos para eliminar.")
			return
		}

		fmt.Println("\n📋 Comercios disponibles para eliminar:")
		for i, t := range tenants {
			fmt.Printf("   [%d] %s\n", i+1, t)
		}
		fmt.Print("\nIngresa el nombre o el número del comercio a eliminar: ")
		input, _ := reader.ReadString('\n')
		input = strings.TrimSpace(input)

		// Si el usuario ingresó un índice numérico (ej: 1, 2)
		if idx, err := strconv.Atoi(input); err == nil && idx >= 1 && idx <= len(tenants) {
			slug = tenants[idx-1]
		} else {
			slug = input
		}
	}

	if slug == "" {
		fmt.Println("❌ Operación cancelada: slug vacío.")
		return
	}

	// Confirmación de seguridad explícita para prevenir borrados accidentales
	fmt.Printf("\n⚠️  ¿Estás SEGURO de eliminar permanentemente a '%s'?\n", slug)
	fmt.Println("   Esto detendrá Docker (-v), borrará la base de datos y eliminará clients/" + slug)
	fmt.Print("   Escribe 's' para confirmar [s/N]: ")

	confirm, _ := reader.ReadString('\n')
	confirm = strings.TrimSpace(strings.ToLower(confirm))

	if confirm != "s" && confirm != "si" {
		fmt.Println("🚫 Eliminación cancelada.")
		return
	}

	if err := dockerMgr.DestroyTenant(ctx, slug, dbUser); err != nil {
		fmt.Printf("❌ Error durante la destrucción: %v\n", err)
	}
}

// getActiveTenants inspecciona el directorio clients/ y retorna una lista ordenada
// alfabéticamente con los comercios existentes, ignorando la plantilla base y archivos ocultos.
func getActiveTenants(rootDir string) []string {
	clientsDir := filepath.Join(rootDir, "clients")
	entries, err := os.ReadDir(clientsDir)
	if err != nil {
		return nil
	}

	var tenants []string
	for _, entry := range entries {
		// Filtramos solo carpetas válidas, ignorando _template y carpetas de sistema (.git, etc.)
		if entry.IsDir() && entry.Name() != "_template" && !strings.HasPrefix(entry.Name(), ".") {
			tenants = append(tenants, entry.Name())
		}
	}

	sort.Strings(tenants) // Ordenamiento alfabético en memoria
	return tenants
}

// getPaths resuelve de manera agnóstica la ruta raíz del monorepositorio (vet-core)
// y el directorio interno de la CLI, independientemente de si el comando se ejecuta
// desde la raíz del proyecto o desde adentro de tools/vetcore-cli/.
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