// apps/admin-portal/lib/widgets/metrics_header.dart
// =============================================================================
// CAPA DE PRESENTACIÓN: CABECERA DE KPIs Y MÉTRICAS DEL CATÁLOGO
// =============================================================================
// Renderiza 4 tarjetas compactas horizontales en la parte superior del inventario:
// 1. Total: Total general de productos/SKUs devueltos por la consulta.
// 2. Vitrina: Productos actualmente visibles y publicados en la tienda web.
// 3. Críticos: Productos con stock <= stock_minimo que requieren reposición.
// 4. Ocultos: Productos pausados o en borrador (no visibles al cliente final).
//
// PRINCIPIOS ARQUITECTÓNICOS:
// - PUREZA PRESENTACIONAL: No calcula métricas ni filtra listas; recibe conteos
//   inmutables calculados previamente por 'CatalogHandler'.
// - ZERO HARDCODING: Colores de acento y alertas provienen exclusivamente de
//   'Theme.of(context).colorScheme' (ej: primary para vitrina, error para críticos).
// - RESPONSIVIDAD: Cada tarjeta se expande equitativamente con 'Expanded' para
//   evitar RenderFlex overflow tanto en móviles pequeños como en desktop.

import 'package:flutter/material.dart';

/// Fila superior de tarjetas métricas (KPIs) de inventario y estado de catálogo.
class MetricsHeader extends StatelessWidget {
  // ===========================================================================
  // 1. CONTEOS NUMÉRICOS INMUTABLES (Provistos por CatalogHandler)
  // ===========================================================================

  /// Cantidad total de productos cargados bajo el filtro activo.
  final int totalCount;

  /// Cantidad de productos con 'prod_visible == true'.
  final int showcaseCount;

  /// Cantidad de productos que están por debajo de su umbral de reposición.
  final int criticalCount;

  /// Cantidad de productos con 'prod_visible == false'.
  final int hiddenCount;

  const MetricsHeader({
    super.key,
    required this.totalCount,
    required this.showcaseCount,
    required this.criticalCount,
    required this.hiddenCount,
  });

  // ===========================================================================
  // 2. CONSTRUCCIÓN DE LA FILA HORIZONTAL DE MÉTRICAS
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    // Resuelve la paleta semántica del tenant activo en runtime
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        children: [
          // -------------------------------------------------------------------
          // TARJETA 1: TOTAL DE PRODUCTOS
          // -------------------------------------------------------------------
          _MetricCard(
            label: 'Total',
            value: '$totalCount',
            sublabel: 'SKUs',
            icon: Icons.inventory_2_outlined,
          ),
          const SizedBox(width: 8),

          // -------------------------------------------------------------------
          // TARJETA 2: ACTIVOS EN VITRINA (Resaltado con color primario del tenant)
          // -------------------------------------------------------------------
          _MetricCard(
            label: 'Vitrina',
            value: '$showcaseCount',
            sublabel: 'Públicos',
            icon: Icons.visibility_outlined,
            accentColor: colorScheme.primary,
          ),
          const SizedBox(width: 8),

          // -------------------------------------------------------------------
          // TARJETA 3: STOCK CRÍTICO / ALERTA (Resaltado con color error semántico)
          // <!> Si el tenant opera en modo 'Sin Stock', este widget puede ocultarse
          // -------------------------------------------------------------------
          _MetricCard(
            label: 'Críticos',
            value: '$criticalCount',
            sublabel: 'Reponer',
            icon: Icons.warning_amber_rounded,
            accentColor: colorScheme.error,
          ),
          const SizedBox(width: 8),

          // -------------------------------------------------------------------
          // TARJETA 4: PRODUCTOS OCULTOS / PAUSADOS
          // -------------------------------------------------------------------
          _MetricCard(
            label: 'Ocultos',
            value: '$hiddenCount',
            sublabel: 'Pausados',
            icon: Icons.visibility_off_outlined,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// SUBCOMPONENTE PRIVADO: TARJETA ATÓMICA DE KPI INDIVIDUAL
// =============================================================================

/// Contenedor estilizado individual que muestra etiqueta, número grande y pie con ícono.
class _MetricCard extends StatelessWidget {
  /// Título de la métrica (ej: 'Total', 'Vitrina', 'Críticos').
  final String label;

  /// Valor numérico formateado como texto (ej: '12', '0').
  final String value;

  /// Texto explicativo inferior (ej: 'SKUs', 'Públicos', 'Reponer').
  final String sublabel;

  /// Ícono identificador complementario.
  final IconData icon;

  /// Color semántico opcional para resaltar la tarjeta (ej: primary o error).
  final Color? accentColor;

  const _MetricCard({
    required this.label,
    required this.value,
    required this.sublabel,
    required this.icon,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Resuelve color del valor: usa el acento si existe, o el texto de superficie por defecto
    final activeColor = accentColor ?? colorScheme.onSurface;

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // 1. TÍTULO DEL KPI (Texto pequeño superior)
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: accentColor ?? colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),

            // 2. VALOR NUMÉRICO PRINCIPAL (Tipografía destacada)
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: activeColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),

            // 3. PIE CON ÍCONO Y SUBLABEL
            Row(
              children: [
                Icon(
                  icon,
                  size: 12,
                  color: accentColor ?? colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    sublabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: accentColor ?? colorScheme.onSurfaceVariant,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}