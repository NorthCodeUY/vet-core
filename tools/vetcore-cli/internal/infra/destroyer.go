// tools/vetcore-cli/internal/infra/destroyer.go


// Package infra implementa la baja limpia y destrucción de recursos de un tenant.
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

// DestroyTenant apaga contenedores Docker, elimina la base de datos en PostgreSQL y borra la carpeta del cliente.
// <!> Modificación quirúrgica: forzado de eliminación directa de contenedores por nombre único con docker rm -f
// DestroyTenant apaga contenedores Docker, elimina la base de datos en PostgreSQL y borra la carpeta del cliente.
func (d *DockerManager) DestroyTenant(ctx context.Context, slug string, dbUser string) error {
	fmt.Println("======================================================")
	fmt.Printf("🗑️  Iniciando eliminación completa del Tenant: %s\n", slug)
	fmt.Println("======================================================")

	// 1. Forzar detención y remoción directa de contenedores por nombre de Docker
	// Esto garantiza que mueran incluso si los archivos .env ya no existen en disco
	containers := []string{
		fmt.Sprintf("backend_%s", slug),
		fmt.Sprintf("nc-web-%s", slug),
		fmt.Sprintf("nc-admin-%s", slug),
	}

	for _, name := range containers {
		fmt.Printf("🛑 Forzando remoción del contenedor: %s...\n", name)
		_ = exec.CommandContext(ctx, "docker", "rm", "-f", name).Run()
	}

	// Remoción adicional por proyecto compose (por si quedaron volúmenes o redes huérfanas)
	projectName := fmt.Sprintf("nc-%s", slug)
	_ = exec.CommandContext(ctx, "docker", "compose", "-f", "docker-compose.base.yml", "-p", projectName, "down", "-v", "--remove-orphans").Run()

	// 2. Eliminar la base de datos física en vet_db_bel
	dbName := strings.ReplaceAll(slug, "-", "_") + "_db"
	fmt.Printf("🗄️  Eliminando base de datos '%s' en vet_db_bel...\n", dbName)

	ctxTimeout, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()

	dropSQL := fmt.Sprintf("DROP DATABASE IF EXISTS \"%s\" WITH (FORCE);", dbName)
	cmdDrop := exec.CommandContext(ctxTimeout, "docker", "exec", "-i", "vet_db_bel", "psql", "-U", dbUser, "-d", "postgres", "-c", dropSQL)
	if out, err := cmdDrop.CombinedOutput(); err != nil {
		fmt.Printf("⚠️  Aviso al eliminar BD: %s (%v)\n", string(out), err)
	} else {
		fmt.Printf("✅ Base de datos '%s' eliminada.\n", dbName)
	}

	// 3. Eliminar la carpeta del cliente en clients/<slug>
	clientDir := filepath.Join(d.rootDir, "clients", slug)
	if _, err := os.Stat(clientDir); err == nil {
		fmt.Printf("📁 Eliminando directorio de archivos: %s...\n", clientDir)
		if err := os.RemoveAll(clientDir); err != nil {
			return fmt.Errorf("error al eliminar directorio %s: %w", clientDir, err)
		}
		fmt.Println("✅ Directorio de cliente eliminado del disco.")
	}

	fmt.Println("======================================================")
	fmt.Printf("✨ ¡El Tenant '%s' ha sido completamente destruido!\n", slug)
	fmt.Println("======================================================")
	return nil
}