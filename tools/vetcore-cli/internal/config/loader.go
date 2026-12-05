// tools/vetcore-cli/internal/config/loader.go


// Package config gestiona las variables de entorno locales y configuración del CLI.
package config

import (
	"bufio"
	"os"
	"path/filepath"
	"strings"
)

// CLIConfig contiene las credenciales fijas de infraestructura.
type CLIConfig struct {
	DBUser      string
	DBPassword  string
	DBContainer string
}

// LoadLocalEnv lee el archivo .env dentro de tools/vetcore-cli/ o la ruta especificada.
func LoadLocalEnv(cliDir string) (*CLIConfig, error) {
	envPath := filepath.Join(cliDir, ".env")
	cfg := &CLIConfig{
		DBUser:      "postgres",   // Valor por defecto si no está definido
		DBContainer: "vet_db_bel", // Nombre estándar del contenedor
	}

	file, err := os.Open(envPath)
	if err != nil {
		// Si el archivo no existe, retornamos los valores por defecto sin frenar
		return cfg, nil
	}
	defer file.Close()

	scanner := bufio.NewScanner(file)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		// Ignorar líneas vacías y comentarios
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}

		parts := strings.SplitN(line, "=", 2)
		if len(parts) != 2 {
			continue
		}

		key := strings.TrimSpace(parts[0])
		val := strings.TrimSpace(parts[1])

		switch key {
		case "DB_USER":
			cfg.DBUser = val
		case "DB_PASSWORD":
			cfg.DBPassword = val
		case "DB_CONTAINER":
			cfg.DBContainer = val
		}
	}

	return cfg, scanner.Err()
}