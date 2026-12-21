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
	fmt.Println("    (Presiona ENTER para dejar el valor sugerido o vacío)")
	fmt.Println("======================================================")

	// 1. Slug (Obligatorio)
	var slug string
	for {
		slug = ask(reader, "📦 Slug único del comercio (ej: quimera-libros)", "")
		if slug != "" {
			break
		}
		fmt.Println("⚠️  El slug es obligatorio.")
	}

	// 2. Datos Comerciales
	businessName := ask(reader, "🏷️  Nombre comercial (ej: Quimera Libros)", "")
	phone := ask(reader, "📞 Teléfono / WhatsApp (ej: 099 412 258)", "")
	address := ask(reader, "📍 Dirección física (ej: Herrera 262, Artigas)", "")

	// 3. Horarios
	weekdays := ask(reader, "🕒 Horario Lunes a Viernes", "Lunes a Viernes: 09:00 – 19:00")
	saturdays := ask(reader, "🕒 Horario Sábados", "Sábados: 09:00 – 13:00")

	// 4. Redes Sociales
	instagram := ask(reader, "📸 Instagram (URL o usuario)", "")
	facebook := ask(reader, "📘 Facebook (URL o usuario)", "")
	tiktok := ask(reader, "🎵 TikTok (URL o usuario)", "")

	// 5. Modo de Despliegue
	mode := ask(reader, "⚙️  Modo de despliegue [fullstack / standalone]", "fullstack")
	if mode != "fullstack" && mode != "standalone" {
		mode = "fullstack"
	}

	// 6. Sub-menú Opcional: Personalización de Módulos (Feature Flags)
	features := scaffold.FeatureFlags{
		HasCart:         true,
		HasProducts:     true,
		HasLocations:    true,
		HasServices:     false,
		HasAppointments: false,
		HasPortfolio:    false,
		IsMaintenance:   false,
	}

	askFeatures := ask(reader, "\n🎛️  ¿Deseas personalizar qué módulos activar (carrito, turnos, etc.)? [s/N]", "N")
	if strings.ToLower(askFeatures) == "s" || strings.ToLower(askFeatures) == "si" {
		features.Customized = true
		features.HasCart = askBool(reader, "   • ¿Activar Carrito de Compras por WhatsApp?", true)
		features.HasProducts = askBool(reader, "   • ¿Activar Catálogo de Productos?", true)
		features.HasServices = askBool(reader, "   • ¿Activar Sección de Servicios?", false)
		features.HasAppointments = askBool(reader, "   • ¿Activar Reserva de Turnos Online?", false)
		features.HasPortfolio = askBool(reader, "   • ¿Activar Galería de Trabajos / Portafolio?", false)
		features.HasEmergencyBtn = askBool(reader, "   • ¿Activar Botón de Urgencias 24h?", false)
		features.HasLocations = askBool(reader, "   • ¿Mostrar Ubicación y Google Maps?", true)
	}

	// 7. Resumen de confirmación
	fmt.Println("\n------------------------------------------------------")
	fmt.Println("📋 Resumen de Configuración:")
	fmt.Printf("   • Slug:         %s\n", slug)
	fmt.Printf("   • Comercio:     %s\n", businessName)
	fmt.Printf("   • Horarios:     %s | %s\n", weekdays, saturdays)
	if features.Customized {
		fmt.Printf("   • Módulos:      Carrito:%t | Productos:%t | Servicios:%t | Turnos:%t\n",
			features.HasCart, features.HasProducts, features.HasServices, features.HasAppointments)
	}
	fmt.Println("------------------------------------------------------")

	confirm := ask(reader, "¿Confirmas el aprovisionamiento? [S/n]", "S")
	isConfirmed := strings.ToLower(confirm) == "s" || strings.ToLower(confirm) == "si" || confirm == ""

	return &WizardResult{
		Slug: slug,
		Mode: mode,
		Contact: scaffold.ContactInfo{
			BusinessName:      businessName,
			Phone:             phone,
			Address:           address,
			WeekdaysSchedule:  weekdays,
			SaturdaysSchedule: saturdays,
			Instagram:         instagram,
			Facebook:          facebook,
			TikTok:            tiktok,
			Features:          features,
		},
		IsConfirmed: isConfirmed,
	}, nil
}

// askBool hace una pregunta de Sí o No y retorna un booleano
func askBool(reader *bufio.Reader, label string, defaultValue bool) bool {
	defaultStr := "S/n"
	if !defaultValue {
		defaultStr = "s/N"
	}

	fmt.Printf("%s [%s]: ", label, defaultStr)
	input, _ := reader.ReadString('\n')
	input = strings.TrimSpace(strings.ToLower(input))

	if input == "" {
		return defaultValue
	}
	return input == "s" || input == "si"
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