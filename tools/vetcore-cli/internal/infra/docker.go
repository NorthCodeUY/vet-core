// tools/vetcore-cli/internal/infra/docker.go
// Package infra gestiona la interacción con Docker, PostgreSQL y orquestación de contenedores.
package infra

import (
	"context"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

// DockerManager encapsula las operaciones sobre Docker y docker-compose.
type DockerManager struct {
	rootDir string
}

// NewDockerManager crea una nueva instancia del orquestador de infraestructura.
func NewDockerManager(rootDir string) *DockerManager {
	return &DockerManager{rootDir: rootDir}
}


// CreateDatabaseIfNotExists crea la base de datos <slug>_db dentro de vet_db_bel.
func (d *DockerManager) CreateDatabaseIfNotExists(ctx context.Context, slug string, dbUser string) error {
	dbName := strings.ReplaceAll(slug, "-", "_") + "_db"

	fmt.Printf("🗄️  Verificando existencia de base de datos '%s' con usuario '%s'...\n", dbName, dbUser)

	ctxTimeout, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()

	// Comprobar si ya existe
	checkSQL := fmt.Sprintf("SELECT 1 FROM pg_database WHERE datname = '%s';", dbName)
	cmdCheck := exec.CommandContext(ctxTimeout, "docker", "exec", "-i", "vet_db_bel", "psql", "-U", dbUser, "-d", "postgres", "-tAc", checkSQL)
	checkOut, err := cmdCheck.Output()
	if err != nil {
		return fmt.Errorf("fallo al consultar base de datos en vet_db_bel (usuario: %s): %s (error: %w)", dbUser, string(checkOut), err)
	}

	if strings.TrimSpace(string(checkOut)) == "1" {
		fmt.Printf("ℹ️  La base de datos '%s' ya existe en PostgreSQL.\n", dbName)
		return nil
	}

	// Crear la base física
	fmt.Printf("⚙️  Creando base de datos '%s' en PostgreSQL...\n", dbName)
	createSQL := fmt.Sprintf("CREATE DATABASE \"%s\";", dbName)
	cmdCreate := exec.CommandContext(ctxTimeout, "docker", "exec", "-i", "vet_db_bel", "psql", "-U", dbUser, "-d", "postgres", "-c", createSQL)
	if out, err := cmdCreate.CombinedOutput(); err != nil {
		return fmt.Errorf("error al ejecutar CREATE DATABASE: %s (error: %w)", string(out), err)
	}

	fmt.Printf("✅ Base de datos '%s' creada exitosamente.\n", dbName)
	return nil
}


// EnsureStaticDir crea el directorio api-backend/static/<slug> necesario para el montaje de volúmenes.
func (d *DockerManager) EnsureStaticDir(slug string) error {
	staticPath := filepath.Join(d.rootDir, "api-backend", "static", slug)
	if err := os.MkdirAll(staticPath, 0755); err != nil {
		if os.IsPermission(err) {
			return fmt.Errorf("permiso denegado al crear %s.\n💡 Solución: Ejecuta en tu terminal: sudo chown -R $USER:$USER api-backend/static", staticPath)
		}
		return fmt.Errorf("error al crear directorio estático %s: %w", staticPath, err)
	}
	return nil
}


// AppendBackendService injecta el nuevo servicio en api-backend/docker-compose.yml justo antes de 'networks:'.
func (d *DockerManager) AppendBackendService(slug string) error {
	composePath := filepath.Join(d.rootDir, "api-backend", "docker-compose.yml")

	content, err := os.ReadFile(composePath)
	if err != nil {
		return fmt.Errorf("no se pudo leer docker-compose.yml: %w", err)
	}

	strContent := string(content)
	serviceName := fmt.Sprintf("backend-%s", slug)

	// Idempotencia: evitar inyectar dos veces el mismo servicio si ya existe
	if strings.Contains(strContent, serviceName+":") {
		fmt.Printf("ℹ️  El servicio '%s' ya está declarado en docker-compose.yml, se omite inyección.\n", serviceName)
		return nil
	}

	// Fragmento YAML a inyectar respetando exactamente la indentación de tu compose
	serviceSnippet := fmt.Sprintf(`
  # ---------------------------------------------------------------------------
  # TENANT: %s
  # Consume variables exclusivamente de .env.%s
  # ---------------------------------------------------------------------------
  %s:
    build: .
    container_name: backend_%s
    restart: always
    env_file:
      - .env.%s
    depends_on:
      - db-vet_bel
    volumes:
      - ./app:/app/app
      - ./static/%s:/app/static
    networks:
      - northcode-net

`, strings.ToUpper(slug), slug, serviceName, slug, slug, slug)

	// Buscamos el punto de corte: justo antes de la sección global "networks:"
	cutPoint := "\nnetworks:"
	idx := strings.Index(strContent, cutPoint)
	if idx == -1 {
		return fmt.Errorf("no se encontró la sección 'networks:' en docker-compose.yml para inyectar el servicio")
	}

	newContent := strContent[:idx] + serviceSnippet + strContent[idx:]

	if err := os.WriteFile(composePath, []byte(newContent), 0644); err != nil {
		return fmt.Errorf("error al guardar cambios en docker-compose.yml: %w", err)
	}

	fmt.Printf("📝 Servicio '%s' agregado a api-backend/docker-compose.yml\n", serviceName)
	return nil
}

// UpBackendService construye (si es necesario) y levanta el nuevo contenedor de backend en segundo plano.
func (d *DockerManager) UpBackendService(ctx context.Context, slug string) error {
	serviceName := fmt.Sprintf("backend-%s", slug)
	fmt.Printf("🚀 Levantando contenedor Docker '%s'...\n", serviceName)

	backendDir := filepath.Join(d.rootDir, "api-backend")

	// docker compose up -d backend-<slug>
	cmd := exec.CommandContext(ctx, "docker", "compose", "up", "-d", serviceName)
	cmd.Dir = backendDir // Ejecutamos el comando desde api-backend/
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr

	if err := cmd.Run(); err != nil {
		return fmt.Errorf("fallo al levantar contenedor %s: %w", serviceName, err)
	}

	return nil
}

// RunInitialSeeds ejecuta scripts/seed_subcategorias.py y scripts/crear_admin.py dentro del nuevo contenedor.
func (d *DockerManager) RunInitialSeeds(ctx context.Context, slug string) error {
	containerName := fmt.Sprintf("backend_%s", slug)
	fmt.Printf("🌱 Esperando 3 segundos a que FastAPI y PostgreSQL estabilicen conexión...\n")
	time.Sleep(3 * time.Second)

	seeds := []string{
		"scripts/seed_subcategorias.py",
		"scripts/crear_admin.py",
	}

	for _, script := range seeds {
		fmt.Printf("🌿 Ejecutando %s en %s...\n", script, containerName)
		cmd := exec.CommandContext(ctx, "docker", "exec", containerName, "python", script)
		cmd.Stdout = os.Stdout
		cmd.Stderr = os.Stderr

		if err := cmd.Run(); err != nil {
			return fmt.Errorf("error al ejecutar seed '%s' en %s: %w", script, containerName, err)
		}
	}

	return nil
}