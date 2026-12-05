// apps/admin-portal/lib/widgets/dashboard_bottom_bar.dart

// =============================================================================
// CAPA DE PRESENTACIÓN: BARRA DE NAVEGACIÓN INFERIOR (BOTTOM BAR)
// =============================================================================
// Widget de navegación táctil optimizado para pantallas móviles y tablets.
// - PUREZA PRESENTACIONAL: No maneja rutas ni estados internos; delega la
//   conmutación de vistas a 'DashboardHandler' mediante callbacks.
// - ZERO HARDCODING: Colores activos e inactivos resueltos dinámicamente
//   desde 'Theme.of(context).colorScheme' según el tenant en runtime.
// - ERGONOMÍA MÓVIL: Protegido con 'SafeArea' inferior para barras gestuales.

import 'package:flutter/material.dart';

/// Barra de navegación inferior que conmuta entre los módulos principales del panel.
class DashboardBottomBar extends StatelessWidget {
  // ===========================================================================
  // 1. PROPIEDADES DE ESTADO Y CONTROL
  // ===========================================================================

  /// Índice numérico de la pestaña actualmente seleccionada:
  /// - `0`: Catálogo e Inventario
  /// - `1`: Alta rápida de Producto
  /// - `2`: Cajas y Bultos físicos
  final int currentIndex;

  /// Callback que notifica al 'DashboardHandler' padre el cambio de pestaña.
  final ValueChanged<int> onTabSelected;

  const DashboardBottomBar({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
  });

  // ===========================================================================
  // 2. CONSTRUCCIÓN ESTRUCTURAL DE LA BARRA
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    // Resuelve la paleta semántica del comercio activo
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        border: Border(
          // Línea divisoria superior sutil para separar el contenido con scroll de la barra fija
          top: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
      ),
      // SafeArea(top: false) previene que la barra inferior de Android/iOS corte los botones
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64, // Altura estándar ergonómica para interacción táctil con el pulgar
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // ---------------------------------------------------------------
              // PESTAÑA 0: CATÁLOGO / INVENTARIO
              // ---------------------------------------------------------------
              // Conmuta a CatalogScreen (Métricas + Buscador + Listado de Productos)
              _BottomBarItem(
                icon: Icons.inventory_2_outlined,
                activeIcon: Icons.inventory_2,
                label: 'Inventario',
                isSelected: currentIndex == 0,
                onTap: () => onTabSelected(0),
              ),

              // ---------------------------------------------------------------
              // PESTAÑA 1: ALTA DE PRODUCTO (+)
              // ---------------------------------------------------------------
              // Abre el formulario maestro para publicar un nuevo artículo
              _BottomBarItem(
                icon: Icons.add_circle_outline,
                activeIcon: Icons.add_circle,
                label: 'Alta',
                isSelected: currentIndex == 1,
                onTap: () => onTabSelected(1),
              ),

              // ---------------------------------------------------------------
              // PESTAÑA 2: CAJAS Y DEPÓSITO
              // ---------------------------------------------------------------
              // Conmuta al módulo de gestión de cajas físicas y lectura de códigos QR
              
              


              _BottomBarItem(
                icon: Icons.all_inbox_outlined,
                activeIcon: Icons.all_inbox,
                label: 'Cajas',
                isSelected: currentIndex == 2,
                // <!> Corregido: el parámetro del widget hijo es 'onTap' (no 'onTabSelected')
                onTap: () => onTabSelected(2),
              ),



            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// SUBCOMPONENTE PRIVADO: BOTÓN INDIVIDUAL DE PESTAÑA
// =============================================================================

/// Botón táctil compuesto por un ícono superior (conmutación contorno/relleno)
/// y una etiqueta de texto inferior.
class _BottomBarItem extends StatelessWidget {
  /// Ícono cuando la pestaña está inactiva (típicamente variante '_outlined').
  final IconData icon;

  /// Ícono cuando la pestaña está activa (típicamente variante sólida/rellena).
  final IconData activeIcon;

  /// Texto descriptivo de la pestaña.
  final String label;

  /// Determina si este botón debe resaltarse con el color primario de marca.
  final bool isSelected;

  /// Acción a ejecutar al tocar el botón.
  final VoidCallback onTap;

  const _BottomBarItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    // Resuelve color dinámico: Primario del tenant si está activo, o gris neutro si está inactivo
    final color = isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Ícono adaptativo (alterna entre versión lineal o sólida)
            Icon(
              isSelected ? activeIcon : icon,
              color: color,
              size: 24,
            ),
            const SizedBox(height: 2),
            // Etiqueta tipográfica
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}