// tools/vetcore-cli/internal/portscanner/scanner.go

// Package portscanner analiza los puertos en uso en clients/*/.env para evitar colisiones.
package portscanner

import (
	"bufio"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
)

var regexFrontendPort = regexp.MustCompile(`^FRONTEND_PORT\s*=\s*(\d+)`)

// PortAllocation contiene los puertos calculados para el nuevo tenant.
type PortAllocation struct {
	N            int
	FrontendPort int
	AdminPort    int
}

// FindNextAvailablePort recorre clients/*/.env buscando el puerto 8100+N más alto y retorna N+1.
func FindNextAvailablePort(rootDir string) (*PortAllocation, error) {
	clientsDir := filepath.Join(rootDir, "clients")
	entries, err := os.ReadDir(clientsDir)
	if err != nil {
		return nil, fmt.Errorf("error al leer directorio clients: %w", err)
	}

	maxN := 0

	for _, entry := range entries {
		// Ignoramos la plantilla y los archivos que no sean carpetas
		if !entry.IsDir() || entry.Name() == "_template" {
			continue
		}

		envPath := filepath.Join(clientsDir, entry.Name(), ".env")
		file, err := os.Open(envPath)
		if err != nil {
			continue
		}

		scanner := bufio.NewScanner(file)
		for scanner.Scan() {
			matches := regexFrontendPort.FindStringSubmatch(scanner.Text())
			if len(matches) == 2 {
				port, err := strconv.Atoi(matches[1])
				if err == nil && port >= 8100 {
					n := port - 8100
					if n > maxN {
						maxN = n
					}
				}
				break
			}
		}
		file.Close()
	}

	nextN := maxN + 1
	return &PortAllocation{
		N:            nextN,
		FrontendPort: 8100 + nextN,
		AdminPort:    8200 + nextN,
	}, nil
}