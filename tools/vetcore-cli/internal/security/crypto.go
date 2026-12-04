// tools/vetcore/security/crypto.go func(

	
// Package security contiene funciones criptográficas y de seguridad para vetcore-cli.
package security

import (
	"crypto/rand"
	"encoding/hex"
	"fmt"
)

// GenerateSecretKey genera una cadena aleatoria de 64 caracteres hexadecimales (32 bytes de entropía).
// Cumple con el estándar de seguridad para tokens JWT y SECRET_KEY de FastAPI.
func GenerateSecretKey() (string, error) {
	// 32 bytes equivalen a 64 caracteres en representación hexadecimal (2 caracteres por byte).
	bytes := make([]byte, 32)

	// rand.Read lee entropía segura del sistema operativo (/dev/urandom en Linux/macOS).
	// A diferencia de math/rand, crypto/rand está diseñado para criptografía.
	_, err := rand.Read(bytes)
	if err != nil {
		// En Go idiomático, siempre envolvemos errores con contexto usando %w
		return "", fmt.Errorf("error al obtener bytes criptográficos: %w", err)
	}

	return hex.EncodeToString(bytes), nil
}