// apps/admin-portal/lib/screens/dashboard_screen.dart
// Propósito: Vista declarativa pura del Shell Administrativo que ensambla la barra
// superior, el banner de ciclo de vida PWA, el cuerpo persistente y la barra inferior.

// =============================================================================
// IMPORTACIONES
// =============================================================================

// Biblioteca fundamental de widgets de Flutter.
import 'package:flutter/material.dart';

// Repositorio de autenticación para inyectarlo en el menú de seguridad. <!>
import 'package:admin_portal/repositories/auth_repository.dart';

// Componentes estructurales del layout.
import 'package:admin_portal/widgets/dashboard_bottom_bar.dart';
import 'package:admin_portal/widgets/dashboard_top_bar.dart';
import 'package:admin_portal/widgets/pwa_status_banner.dart';

// <!> Importaciones relativas seguras
import '../repositories/auth_repository.dart';
import '../widgets/dashboard_bottom_bar.dart';
import '../widgets/dashboard_top_bar.dart';
import '../widgets/pwa_status_banner.dart';



// =============================================================================
// CLASE PRINCIPAL: DashboardScreen
// =============================================================================

/// Vista puramente declarativa del Shell Administrativo.
///
/// Sigue el patrón `Screen + Handler`: no administra estado de sesión, índices
/// de navegación ni lógica de red; recibe el contenido activo desde
/// `DashboardHandler` y delega todas las intenciones mediante callbacks.
class DashboardScreen extends StatelessWidget {
  // ===========================================================================
  // 1. ESTADO Y CALLBACKS DELEGADOS POR EL HANDLER
  // ===========================================================================

  /// Índice de la pestaña actualmente activa en [DashboardBottomBar] (0: Catálogo, 1: Crear, etc.).
  final int activeIndex;
  /// Contenido principal del módulo seleccionado (habitualmente un `IndexedStack` para preservar estado).
  final Widget activeBody;

  /// Repositorio de autenticación que alimenta el modal de cambio de clave en la barra superior. <!>
  final AuthRepository authRepository;

  /// Callback disparado al seleccionar una pestaña en la barra inferior táctil.
  final ValueChanged<int> onTabSelected;

  /// Callback disparado desde el menú superior para abrir ajustes del comercio.
  final VoidCallback onSettings;

  /// Callback disparado desde el menú superior para revocar la sesión JWT.
  final VoidCallback onLogout;

  /// Callback opcional ejecutado cuando el operador actualiza su perfil o contraseña con éxito. <!>
  final VoidCallback? onProfileUpdated;












  // ===========================================================================
  // 2. CONSTRUCTOR
  // ===========================================================================

  /// Construye el contenedor estructural [DashboardScreen] con sus dependencias requeridas.
  const DashboardScreen({
    super.key,
    required this.activeIndex,
    required this.activeBody,
    required this.authRepository, // Requerido para enlazar con DashboardTopBar <!>
    required this.onTabSelected,
    required this.onSettings,
    required this.onLogout,
    this.onProfileUpdated,
  });

  // ===========================================================================
  // 3. CONSTRUCCIÓN DE INTERFAZ
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    // Obtenemos el esquema de colores dinámico del tenant (Zero Hardcoding).
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      // Resuelve el fondo desde el ColorScheme del tenant.
      backgroundColor: colorScheme.surface,
      appBar: DashboardTopBar(
        authRepository: authRepository, // Resuelve el error de parámetros faltantes
        onSettingsPressed: onSettings,
        onLogoutPressed: onLogout,
        onProfileUpdated: onProfileUpdated,
      ),

      // --- CUERPO PRINCIPAL ---
      // Coloca PwaStatusBanner sobre el módulo activo sin alterar el espacio de tabs.
      body: Column(
        children: [
          // Banner flotante automático que avisa al usuario si hay nueva versión PWA
          const PwaStatusBanner(),

          // El módulo activo se expande para ocupar todo el resto de la pantalla
          Expanded(child: activeBody),
        ],
      ),

      // --- BARRA INFERIOR DE ACCIÓN TÁCTIL ---
      bottomNavigationBar: DashboardBottomBar(
        currentIndex: activeIndex,
        onTabSelected: onTabSelected,
      ),
    );
  }
}