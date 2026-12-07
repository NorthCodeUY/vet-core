// apps/admin-portal/lib/config/tenant_config.dart

// =============================================================================
// INFRAESTRUCTURA MULTI-TENANT: PARSER Y CONFIGURACIÓN EN RUNTIME
// =============================================================================

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Modelo inmutable de configuración e identidad corporativa del comercio activo.
///
/// **Principio Arquitectónico SaaS (Zero Hardcoding):**
/// Esta clase desacopla totalmente el código fuente de los datos comerciales.
/// No existen URLs de logos, nombres de empresas ni colores fijos en la UI;
/// toda la aplicación se hidrata en tiempo de ejecución a partir del archivo
/// JSON inyectado en `assets/tenant/config.json`.
class TenantConfig {
  // ---------------------------------------------------------------------------
  // 1. PROPIEDADES INMUTABLES DEL TENANT
  // ---------------------------------------------------------------------------

  /// Identificador único del comercio (Slug del silo, ej: "valeria_beltramelli").
  final String id;

  /// Nombre comercial de la empresa para barras de título y reportes.
  final String businessName;

  /// Rubro operativo para determinar la variante del formulario de producto
  /// (Valores estándar: "veterinary", "clothing", "automotive", "standard").
  final String businessType;

  /// Paleta de colores corporativos resuelta dinámicamente para Material 3.
  final TenantTheme theme;

  /// Interruptores booleanos que activan o desactivan módulos enteros en la UI.
  final TenantFeatures features;

  /// Ruta relativa o URL remota del imagotipo oficial de la empresa.
  final String logoUrl;

  // ---------------------------------------------------------------------------
  // 2. CONSTRUCTOR CONSTANTE
  // ---------------------------------------------------------------------------

  /// Crea una instancia inmutable de [TenantConfig].
  ///
  /// [@param id] Identificador alfanumérico único del tenant.
  /// [@param businessName] Nombre oficial de la empresa.
  /// [@param businessType] Segmento comercial ("veterinary", "standard", etc.).
  /// [@param theme] Tokens semánticos de color corporativo.
  /// [@param features] Mapa de banderas de funcionalidad activas.
  /// [@param logoUrl] Ruta del archivo de imagen del logotipo.
  const TenantConfig({
    required this.id,
    required this.businessName,
    this.businessType = 'standard',
    required this.theme,
    required this.features,
    required this.logoUrl,
  });

  // ---------------------------------------------------------------------------
  // 3. CARGADOR EN RUNTIME (Asset Loader)
  // ---------------------------------------------------------------------------

  /// Carga y deserializa de forma asíncrona el archivo de configuración del tenant.
  ///
  /// Lee el archivo `assets/tenant/config.json` montado en el contenedor o empaquetado
  /// en el bundle. Si el archivo no existe o está corrupto, captura la excepción y
  /// retorna una configuración por defecto mediante [TenantConfig.fallback].
  ///
  /// [@return] Una instancia válida y segura de [TenantConfig].
  static Future<TenantConfig> loadFromAssets() async {
    try {
      // 1. Lee el archivo físico montado en caliente como un String crudo.
      final jsonString = await rootBundle.loadString('assets/tenant/config.json');

      // 2. Transforma el String JSON en un Map dinámico de Dart.
      final Map<String, dynamic> data = json.decode(jsonString);

      // 3. Construye el modelo fuertemente tipado.
      return TenantConfig.fromJson(data);
    } catch (e) {
      // Registro defensivo: evita que la pantalla quede en blanco ante errores de montaje.
      debugPrint('⚠️ [TenantConfig] No se pudo cargar config.json, usando fallback: $e');
      return TenantConfig.fallback();
    }
  }

  // ---------------------------------------------------------------------------
  // 4. FACTORY DESERIALIZADOR (JSON -> Objeto Dart)
  // ---------------------------------------------------------------------------

  /// Construye un [TenantConfig] a partir de un mapa de clave-valor.
  ///
  /// Aplica una estrategia de **fusión defensiva**:
  /// Soporta indistintamente JSONs provenientes de la tienda pública (`features`)
  /// o del panel administrativo legacy (`admin_modules`), combinando ambas fuentes
  /// para que ninguna bandera de funcionalidad quede en falso por error de clave.
  ///
  /// [@param json] Mapa deserializado del archivo `config.json` o `config_admin.json`.
  /// [@return] Instancia tipada de [TenantConfig].
  factory TenantConfig.fromJson(Map<String, dynamic> json) {
    // Unificación de módulos: si el JSON usa 'features' o 'admin_modules', fusiona ambos.
    final mergedFeatures = <String, dynamic>{
      if (json['features'] is Map<String, dynamic>)
        ...(json['features'] as Map<String, dynamic>),
      if (json['admin_modules'] is Map<String, dynamic>)
        ...(json['admin_modules'] as Map<String, dynamic>),
    };

    return TenantConfig(
      // Soporta tanto 'id' como 'tenant_id' para garantizar interoperabilidad.
      id: json['id'] ?? json['tenant_id'] ?? 'default_tenant',
      businessName: json['business_name'] ?? 'Portal Administrativo',
      businessType: json['business_type'] ?? 'standard',
      theme: TenantTheme.fromJson(json['theme'] ?? {}),
      features: TenantFeatures.fromJson(mergedFeatures),
      logoUrl: json['branding']?['logo_url'] ?? 'assets/tenant/logo.png',
    );
  }

  // ---------------------------------------------------------------------------
  // 5. CONFIGURACIÓN DE RESPALDO (Fallback Resiliente)
  // ---------------------------------------------------------------------------

  /// Genera una configuración neutra segura de emergencia.
  ///
  /// Se ejecuta automáticamente si el archivo de configuración del cliente está ausente,
  /// permitiendo que el portal administrativo arranque con colores base institucionales.
  ///
  /// [@return] [TenantConfig] predeterminado con valores por defecto.
  factory TenantConfig.fallback() {
    return const TenantConfig(
      id: 'default',
      businessName: 'VetCore Admin',
      businessType: 'standard',
      theme: TenantTheme(
        primary: Color(0xFF275D9E),
        secondary: Color(0xFFDAEBD4),
        dark: Color(0xFF004D40),
        surface: Colors.white,
        error: Color(0xFFDC2626),
      ),
      features: TenantFeatures(
        hasProducts: true,
        hasServices: true,
        hasAppointments: false,
        hasHealthPlans: false,
        hasAiAssistant: false,
        hasStockControl: true,
      ),
      logoUrl: 'assets/tenant/logo.png',
    );
  }
}

// =============================================================================
// SUBMODELO: PALETA DE COLORES SEMÁNTICOS (TenantTheme)
// =============================================================================

/// Encapsula los tokens de color corporativos inyectados por el tenant activo.
class TenantTheme {
  /// Color primario de marca (Botones principales, enlaces, elementos destacados).
  final Color primary;

  /// Color secundario de apoyo (Badges, etiquetas, fondos suaves).
  final Color secondary;

  /// Tono oscuro estructural para barras de navegación o encabezados.
  final Color dark;

  /// Fondo de tarjetas de producto, inputs y áreas de contenido.
  final Color surface;

  /// Color semántico para acciones destructivas y estados críticos.
  final Color error;

  const TenantTheme({
    required this.primary,
    required this.secondary,
    required this.dark,
    required this.surface,
    required this.error,
  });

  /// Parsea la sección `"theme"` del JSON transformando Strings hexadecimales en objetos [Color].
  ///
  /// [@param json] Mapa con los valores hexadecimales (ej: `{"primary": "#275D9E"}`).
  factory TenantTheme.fromJson(Map<String, dynamic> json) {
    return TenantTheme(
      primary: _hexToColor(json['primary'], const Color(0xFF275D9E)),
      secondary: _hexToColor(json['secondary'], const Color(0xFFDAEBD4)),
      dark: _hexToColor(json['dark'], const Color(0xFF004D40)),
      surface: _hexToColor(json['surface'], Colors.white),
      error: _hexToColor(json['error'], const Color(0xFFDC2626)),
    );
  }

  /// Convierte una cadena Hexadecimal (`#RRGGBB` o `#AARRGGBB`) a un [Color] nativo de Flutter.
  ///
  /// Si el String es nulo, inválido o está vacío, devuelve inmediatamente el [fallback].
  ///
  /// [@param hexString] Cadena recibida del JSON (ej: "#275D9E" o "275D9E").
  /// [@param fallback] Color de respaldo obligatorio ante fallos de formato.
  /// [@return] Instancia de [Color] lista para usar en el árbol de widgets.
  static Color _hexToColor(String? hexString, Color fallback) {
    if (hexString == null || hexString.isEmpty) return fallback;

    // 1. Elimina el símbolo numeral (#) y espacios en blanco accidentales.
    final cleanHex = hexString.replaceAll('#', '').trim();

    try {
      // 2. Si tiene 6 caracteres (RRGGBB), antepone 'FF' para fijar opacidad al 100% (AARRGGBB).
      if (cleanHex.length == 6) {
        return Color(int.parse('FF$cleanHex', radix: 16));
      }
      // 3. Si ya incluye canal Alfa de 8 caracteres (AARRGGBB), parsea directo en base 16.
      else if (cleanHex.length == 8) {
        return Color(int.parse(cleanHex, radix: 16));
      }
    } catch (_) {
      // Si el formato hexadecimal es inválido, devuelve el color de respaldo sin romper la app.
      return fallback;
    }

    return fallback;
  }
}

// =============================================================================
// SUBMODELO: BANDERAS DE FUNCIONALIDAD (TenantFeatures)
// =============================================================================

/// Banderas booleanas (Feature Flags) para activar o esconder módulos en runtime.
class TenantFeatures {
  /// Habilita el módulo de catálogo, inventario y productos.
  final bool hasProducts;

  /// Habilita la sección de servicios profesionales y clínicas.
  final bool hasServices;

  /// Habilita la agenda y reserva de turnos online.
  final bool hasAppointments;

  /// Habilita suscripciones, paquetes promocionales y planes de salud.
  final bool hasHealthPlans;

  /// Habilita las acciones asistidas por Inteligencia Artificial (Autocompletar fichas y visión). <!>
  final bool hasAiAssistant;

  /// Determina si el comercio controla stock físico o vende sin inventario (servicios/a pedido). <!>
  final bool hasStockControl;

  const TenantFeatures({
    required this.hasProducts,
    required this.hasServices,
    required this.hasAppointments,
    required this.hasHealthPlans,
    this.hasAiAssistant = false,
    this.hasStockControl = true,
  });

  /// Parsea el mapa de características con tolerancia a claves sinónimas entre Backend y Frontend.
  ///
  /// [@param json] Mapa unificado de características.
  factory TenantFeatures.fromJson(Map<String, dynamic> json) {
    return TenantFeatures(
      // Evalúa 'has_products' de la tienda o 'has_products_catalog' del panel admin
      hasProducts:
          json['has_products'] ?? json['has_products_catalog'] ?? false,
      hasServices: json['has_services'] ?? false,
      // Evalúa 'has_appointments' o 'has_appointments_agenda'
      hasAppointments:
          json['has_appointments'] ?? json['has_appointments_agenda'] ?? false,
      hasHealthPlans: json['has_health_plans'] ?? false,
      // Bandera de Asistente de IA (OpenAI / Gemini)
      hasAiAssistant: json['has_ai_assistant'] ?? false,
      // Bandera de control de inventario (por defecto true si no está especificado)
      hasStockControl: json['has_stock_control'] ?? json['requires_stock'] ?? true,
    );
  }
}