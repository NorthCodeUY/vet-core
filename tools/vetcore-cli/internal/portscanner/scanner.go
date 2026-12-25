// tools/vetcore-cli/internal/portscanner/scanner.go
// Package portscanner analiza los puertos en uso en disco y comprueba la disponibilidad física de sockets en el host.
package portscanner

import (
	"bufio"
	"fmt"
	"net"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
)

var regexFrontendPort = regexp.MustCompile(`^FRONTEND_PORT\s*=\s*(\d+)`)

// PortAllocation contiene los puertos calculados y garantizados libres para el nuevo tenant.
type PortAllocation struct {
	N            int
	FrontendPort int
	AdminPort    int
}

// FindNextAvailablePort calcula el siguiente slot N y verifica físicamente que ni FRONTEND_PORT ni ADMIN_PORT estén ocupados.
func FindNextAvailablePort(rootDir string) (*PortAllocation, error) {
	clientsDir := filepath.Join(rootDir, "clients")
	entries, err := os.ReadDir(clientsDir)
	if err != nil {
		return nil, fmt.Errorf("error al leer directorio clients: %w", err)
	}

	maxN := 0

	// 1. Escaneo en disco de los .env existentes
	for _, entry := range entries {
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

	// 2. Verificación real en el Host (Socket Ping): busca un slot N donde ambos puertos estén 100% libres
	candidateN := maxN + 1
	for {
		frontPort := 8100 + candidateN
		adminPort := 8200 + candidateN

		// Comprobamos si ambos puertos están realmente desocupados en el sistema operativo
		if isPortFree(frontPort) && isPortFree(adminPort) {
			return &PortAllocation{
				N:            candidateN,
				FrontendPort: frontPort,
				AdminPort:    adminPort,
			}, nil
		}

		// Si alguno está ocupado (por un contenedor huérfano), saltamos al siguiente slot
		candidateN++
	}
}

// isPortFree intenta abrir temporalmente un listener TCP local. Si falla, el puerto está ocupado en el host.
func isPortFree(port int) bool {
	addr := fmt.Sprintf("0.0.0.0:%d", port)
	ln, err := net.Listen("tcp", addr)
	if err != nil {
		return false // Puerto en uso
	}
	_ = ln.Close() // Liberamos inmediatamente
	return true
}