// tools/vetcore-cli/internal/config/loader.go
// <!> Modificación quirúrgica: soporte para credenciales maestras de R2, IA y base de datos
package config

import (
	"bufio"
	"os"
	"path/filepath"
	"strings"
)

// CLIConfig contiene las credenciales fijas de infraestructura.
type CLIConfig struct {
	DBUser        string
	DBPassword    string
	DBContainer   string
	AIKey         string
	R2AccountID   string
	R2EndpointURL string
}

// LoadLocalEnv lee el archivo .env privado de la CLI.
func LoadLocalEnv(cliDir string) (*CLIConfig, error) {
	envPath := filepath.Join(cliDir, ".env")
	cfg := &CLIConfig{
		DBUser:      "postgres",
		DBContainer: "vet_db_bel",
	}

	file, err := os.Open(envPath)
	if err != nil {
		return cfg, nil
	}
	defer file.Close()

	scanner := bufio.NewScanner(file)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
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
		case "AI_API_KEY":
			cfg.AIKey = val
		case "R2_ACCOUNT_ID":
			cfg.R2AccountID = val
		case "R2_ENDPOINT_URL":
			cfg.R2EndpointURL = val
		}
	}

	return cfg, scanner.Err()
}