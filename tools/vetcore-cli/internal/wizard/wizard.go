//tools/vetcore-cli/internal/wizard/wizard.go

// Package wizard implementa el cuestionario interactivo de terminal para captura de datos del tenant.
package wizard

import (
	"bufio"
	"fmt"
	"os"
	"strings"

	"vetcore-cli/internal/scaffold"
)

// WizardResult encapsula todos los datos recolectados interactivamente.
type WizardResult struct {
	Slug        string
	Mode        string
	Contact     scaffold.ContactInfo
	IsConfirmed bool
}






























// Run lanza el cuestionario interactivo en la terminal.
func Run() (*WizardResult, error) {
	reader := bufio.NewReader(os.Stdin)

	fmt.Println("======================================================")
	fmt.Println("🧙 [vetcore-cli] Asistente de Alta de Nuevo Comercio")
	fmt.Println("    (Presiona ENTER para dejar vacío cualquier campo opcional)")
	fmt.Println("======================================================")

	// 1. Slug (Obligatorio)
	var slug string
	for {
		slug = ask(reader, "📦 Slug único del comercio (solo minúsculas y guiones, ej: quimera-libros)", "")
		if slug != "" {
			break
		}
		fmt.Println("⚠️  El slug es obligatorio para crear las carpetas y contenedores.")
	}

	// 2. Datos Comerciales Opcionales
	businessName := ask(reader, "🏷️  Nombre comercial (ej: Quimera Libros)", "")
	phone := ask(reader, "📞 Teléfono / WhatsApp de contacto (ej: 099 412 258)", "")
	address := ask(reader, "📍 Dirección física (ej: Herrera 262, Artigas)", "")
	instagram := ask(reader, "📸 Instagram (ej: @librosquimera o URL)", "")
	facebook := ask(reader, "📘 Facebook (URL o nombre)", "")
	tiktok := ask(reader, "🎵 TikTok (ej: @librosquimera o URL)", "")
	bankAccount := ask(reader, "🏦 Cuenta bancaria (opcional)", "")

	// 3. Perfil de Despliegue
	mode := ask(reader, "⚙️  Modo de despliegue [fullstack / standalone]", "fullstack")
	if mode != "fullstack" && mode != "standalone" {
		mode = "fullstack"
	}

	// 4. Resumen y Confirmación
	fmt.Println("\n------------------------------------------------------")
	fmt.Println("📋 Resumen del Nuevo Comercio:")
	fmt.Printf("   • Slug:         %s\n", slug)
	fmt.Printf("   • Nombre:       %s\n", businessName)
	fmt.Printf("   • Modo:         %s\n", mode)
	fmt.Printf("   • WhatsApp:     %s\n", phone)
	fmt.Printf("   • Dirección:    %s\n", address)
	fmt.Printf("   • Instagram:    %s\n", instagram)
	fmt.Printf("   • Facebook:     %s\n", facebook)
	fmt.Printf("   • TikTok:       %s\n", tiktok)
	fmt.Println("------------------------------------------------------")

	confirm := ask(reader, "¿Deseas iniciar el aprovisionamiento ahora? [S/n]", "S")
	isConfirmed := strings.ToLower(confirm) == "s" || strings.ToLower(confirm) == "si" || confirm == ""









// <!> Modificación quirúrgica: corrección de tipeo en el campo BusinessName de scaffold.ContactInfo
	return &WizardResult{
		Slug: slug,
		Mode: mode,
		Contact: scaffold.ContactInfo{
			BusinessName: businessName, // Corregido: se quitó la 'x' accidental
			Phone:        phone,
			Address:      address,
			Instagram:    instagram,
			Facebook:     facebook,
			TikTok:       tiktok,
			BankAccount:  bankAccount,
		},
		IsConfirmed: isConfirmed,
	}, nil





}

func ask(reader *bufio.Reader, label string, defaultValue string) string {
	if defaultValue != "" {
		fmt.Printf("%s [%s]: ", label, defaultValue)
	} else {
		fmt.Printf("%s: ", label)
	}

	input, _ := reader.ReadString('\n')
	input = strings.TrimSpace(input)

	if input == "" {
		return defaultValue
	}
	return input
}