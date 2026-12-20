// tools/vetcore-cli/internal/infra/docker.go
// Package infra gestiona la interacción con PostgreSQL, deploy.sh y los scripts del backend.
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

// DockerManager ejecuta comandos de infraestructura.
type DockerManager struct {
	rootDir string
}

// NewDockerManager inicializa el gestor de Docker.
func NewDockerManager(rootDir string) *DockerManager {
	return &DockerManager{rootDir: rootDir}
}

// CreateDatabaseIfNotExists crea la base física <slug>_db en vet_db_bel si no existe.
func (d *DockerManager) CreateDatabaseIfNotExists(ctx context.Context, slug string, dbUser string) error {
	dbName := strings.ReplaceAll(slug, "-", "_") + "_db"
	fmt.Printf("🗄️  Verificando existencia de base de datos '%s' con usuario '%s'...\n", dbName, dbUser)

	ctxTimeout, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()

	checkSQL := fmt.Sprintf("SELECT 1 FROM pg_database WHERE datname = '%s';", dbName)
	cmdCheck := exec.CommandContext(ctxTimeout, "docker", "exec", "-i", "vet_db_bel", "psql", "-U", dbUser, "-d", "postgres", "-tAc", checkSQL)
	out, _ := cmdCheck.Output()

	if strings.TrimSpace(string(out)) == "1" {
		fmt.Printf("ℹ️  La base de datos '%s' ya existe.\n", dbName)
		return nil
	}

	fmt.Printf("⚙️  Creando base de datos '%s' en PostgreSQL...\n", dbName)
	createSQL := fmt.Sprintf("CREATE DATABASE \"%s\";", dbName)
	cmdCreate := exec.CommandContext(ctxTimeout, "docker", "exec", "-i", "vet_db_bel", "psql", "-U", dbUser, "-d", "postgres", "-c", createSQL)
	if errOut, err := cmdCreate.CombinedOutput(); err != nil {
		return fmt.Errorf("error al ejecutar CREATE DATABASE: %s (%w)", string(errOut), err)
	}

	fmt.Printf("✅ Base de datos '%s' creada con éxito.\n", dbName)
	return nil
}

// ExecuteDeploy invoca ./deploy.sh <slug> para levantar el stack modular del cliente.
func (d *DockerManager) ExecuteDeploy(ctx context.Context, slug string) error {
	fmt.Printf("🚀 Desplegando stack con ./deploy.sh %s...\n", slug)
	deployScript := filepath.Join(d.rootDir, "deploy.sh")

	cmd := exec.CommandContext(ctx, "bash", deployScript, slug)
	cmd.Dir = d.rootDir
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr

	if err := cmd.Run(); err != nil {
		return fmt.Errorf("fallo al ejecutar deploy.sh: %w", err)
	}

	return nil
}

// CreateDefaultAdmin crea el superusuario admin@<slug>.com con password por defecto 654321.
func (d *DockerManager) CreateDefaultAdmin(ctx context.Context, slug string) error {
	containerName := fmt.Sprintf("backend_%s", slug)
	adminEmail := fmt.Sprintf("admin@%s.com", slug)
	adminPassword := "654321"

	fmt.Printf("🌱 Esperando estabilización del contenedor %s...\n", containerName)
	time.Sleep(3 * time.Second)

	fmt.Printf("👤 Creando administrador (%s) en %s...\n", adminEmail, containerName)

	cmd := exec.CommandContext(ctx, "docker", "exec",
		"-e", fmt.Sprintf("ADMIN_EMAIL=%s", adminEmail),
		"-e", fmt.Sprintf("ADMIN_PASSWORD=%s", adminPassword),
		containerName, "python", "scripts/crear_admin.py",
	)
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr

	if err := cmd.Run(); err != nil {
		return fmt.Errorf("error al ejecutar crear_admin.py: %w", err)
	}

	fmt.Printf("✅ Superusuario creado: %s | Contraseña: %s\n", adminEmail, adminPassword)
	return nil
}