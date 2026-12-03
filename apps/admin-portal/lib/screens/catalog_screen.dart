// apps/admin-portal/lib/screens/catalog_screen.dart
// =============================================================================
// CAPA DE PRESENTACIÓN: PANTALLA PRINCIPAL DE CATÁLOGO Y VITRINA
// =============================================================================
// Esta vista sigue el patrón Screen + Handler de Clean Architecture:
// - PUREZA UI: Cero llamadas a Dio/HTTP, cero cálculo de estados o URLs quemadas.
// - REACTIVIDAD: Recibe datos inmutables y delega acciones al 'CatalogHandler'.
// - SCROLL EFICIENTE: Usa un único ListView.builder para reciclar memoria (lazy).

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:admin_portal/models/product/product.dart';
import 'package:admin_portal/widgets/metrics_header.dart';
import 'package:admin_portal/widgets/product_card_item.dart';
import 'package:admin_portal/widgets/search_and_filters.dart';

/// Vista principal que renderiza métricas de inventario, buscador y tarjetas de productos.
class CatalogScreen extends StatelessWidget {
  // ===========================================================================
  // 1. ESTADO GLOBAL DE DATOS (Provisto por CatalogHandler)
  // ===========================================================================

  /// `true` mientras descarga los productos por primera vez al abrir la pantalla.
  final bool isLoading;

  /// `true` mientras el usuario escribe en el buscador y el backend filtra en vivo.
  final bool isSearching;

  /// Mensaje si se cae internet o el backend responde error (ej: 500, 404).
  final String? errorMessage;

  /// Colección de productos que pasaron los filtros activos y deben dibujarse.
  final List<Product> products;

  // ===========================================================================
  // 2. DATOS DE LOS COMPONENTES SUPERIORES (Métricas y Filtros)
  // ===========================================================================

  /// Número total de productos registrados en el catálogo.
  final int totalCount;

  /// Cantidad de productos con `prod_visible == true` (publicados en vitrina).
  final int showcaseCount;

  /// Cantidad de productos con stock por debajo del mínimo configurado.
  final int criticalCount;

  /// Cantidad de productos pausados u ocultos de la tienda pública.
  final int hiddenCount;

  /// Texto actual escrito en la barra de búsqueda.
  final String searchQuery;

  /// Filtro de estado seleccionado ('all', 'showcase', 'critical', 'hidden').
  final String activeFilter;

  /// Lista de categorías leídas de FastAPI (`GET /api/categorias`) para el selector.
  final List<Category> categories;

  /// ID de la categoría activa en el filtro (`null` significa "todas").
  final int? selectedCategoryId;

  /// Notifica al handler que el usuario cambió el chip de estado.
  final ValueChanged<String> onFilterChanged;

  /// Notifica al handler que el usuario tipeó en la barra de búsqueda.
  final ValueChanged<String> onSearchChanged;

  /// Notifica al handler que se eligió otra categoría en el menú desplegable.
  final ValueChanged<int?> onCategoryChanged;

  /// Notifica al handler que se pulsó la "X" para reiniciar todos los filtros.
  final VoidCallback onClearFilters;

  // ===========================================================================
  // 3. ACCIONES Y DISPARADORES SOBRE CADA PRODUCTO
  // ===========================================================================

  /// Disparado al deslizar hacia abajo (Pull-To-Refresh) para recargar el listado.
  final Future<void> Function() onRefresh;

  /// Disparado al conmutar el switch "Visible" (`prod_visible`).
  final void Function(Product product, bool isVisible) onToggleShowcase;

  /// Disparado al conmutar el switch "Disponible" (`prod_disponible`).
  final void Function(Product product) onToggleAvailability;

  /// Disparado al conmutar "Permitir sin stock / Encargar" (`prod_per_sin_stock`).
  final void Function(Product product, bool allowBackorder) onToggleBackorder;

  /// Disparado al presionar la camarita sobre la foto para tomar o cambiar la imagen.
  final void Function(Product product, ImageSource source) onQuickPickImage;

  /// Disparado al pulsar "Vista previa" para emular la tarjeta de la tienda web.
  final void Function(Product product) onPreviewProduct;

  /// Disparado al pulsar "Generar QR" para ver o imprimir el código QR del producto.
  final void Function(Product product) onGenerateQr;

  /// Disparado al pulsar "Editar" para abrir el formulario completo maestro.
  final void Function(Product product) onEditProduct;

  /// Disparado al pulsar el botón rojo "Eliminar" (baja lógica).
  final void Function(Product product) onDeleteProduct;

  /// Disparado al pulsar el botón flotante "+ Nuevo Producto".
  final VoidCallback onCreateProduct;

  // ===========================================================================
  // 4. CONSTRUCTOR
  // ===========================================================================

  const CatalogScreen({
    super.key,
    required this.isLoading,
    this.isSearching = false,
    this.errorMessage,
    required this.products,
    required this.totalCount,
    required this.showcaseCount,
    required this.criticalCount,
    required this.hiddenCount,
    required this.searchQuery,
    required this.activeFilter,
    required this.categories,
    required this.selectedCategoryId,
    required this.onFilterChanged,
    required this.onSearchChanged,
    required this.onCategoryChanged,
    required this.onClearFilters,
    required this.onRefresh,
    required this.onToggleShowcase,
    required this.onToggleAvailability,
    required this.onToggleBackorder,
    required this.onQuickPickImage,
    required this.onPreviewProduct,
    required this.onGenerateQr,
    required this.onEditProduct,
    required this.onDeleteProduct,
    required this.onCreateProduct,
  });

  // ===========================================================================
  // 5. RENDERIZADO DEL SCAFFOLD Y SWITCH DE ESTADOS
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    // Zero Hardcoding: El color de fondo proviene del tema del tenant activo.
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      // BOTÓN FLOTANTE INFERIOR: Acceso directo a alta de producto
      floatingActionButton: FloatingActionButton.extended(
        onPressed: onCreateProduct,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo Producto'),
        tooltip: 'Registrar un nuevo producto en el catálogo',
      ),
      // PULL TO REFRESH: Envuelve todo el cuerpo para permitir recarga táctil
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: _buildBody(),
      ),
    );
  }

  /// Conmuta la interfaz según los 3 estados posibles:
  /// 1. Cargando datos iniciales  -> _CatalogLoadingState
  /// 2. Error de red / backend   -> _CatalogErrorState
  /// 3. Datos listos             -> _CatalogContentList
  Widget _buildBody() {
    if (isLoading) {
      return const _CatalogLoadingState();
    }

    if (errorMessage != null) {
      return _CatalogErrorState(
        message: errorMessage!,
        onRetry: onRefresh,
      );
    }

    return _CatalogContentList(
      isSearching: isSearching,
      totalCount: totalCount,
      showcaseCount: showcaseCount,
      criticalCount: criticalCount,
      hiddenCount: hiddenCount,
      searchQuery: searchQuery,
      activeFilter: activeFilter,
      categories: categories,
      selectedCategoryId: selectedCategoryId,
      onFilterChanged: onFilterChanged,
      onSearchChanged: onSearchChanged,
      onCategoryChanged: onCategoryChanged,
      onClearFilters: onClearFilters,
      products: products,
      onToggleShowcase: onToggleShowcase,
      onToggleAvailability: onToggleAvailability,
      onToggleBackorder: onToggleBackorder,
      onQuickPickImage: onQuickPickImage,
      onPreviewProduct: onPreviewProduct,
      onGenerateQr: onGenerateQr,
      onEditProduct: onEditProduct,
      onDeleteProduct: onDeleteProduct,
    );
  }
}

// =============================================================================
// SUBCOMPONENTE PRIVADO: LISTADO SCROLLABLE EFICIENTE (LAZY)
// =============================================================================

/// Ensambla en un único scroll vertical:
/// - Fila de métricas (MetricsHeader)
/// - Buscador y chips (SearchAndFilters)
/// - Tarjetas de productos (ProductCardItem) o pantalla vacía si no hay resultados
class _CatalogContentList extends StatelessWidget {
  final bool isSearching;
  final int totalCount;
  final int showcaseCount;
  final int criticalCount;
  final int hiddenCount;
  final String searchQuery;
  final String activeFilter;
  final List<Category> categories;
  final int? selectedCategoryId;
  final ValueChanged<String> onFilterChanged;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<int?> onCategoryChanged;
  final VoidCallback onClearFilters;
  final List<Product> products;
  final void Function(Product, bool) onToggleShowcase;
  final void Function(Product) onToggleAvailability;
  final void Function(Product, bool) onToggleBackorder;
  final void Function(Product, ImageSource) onQuickPickImage;
  final void Function(Product) onPreviewProduct;
  final void Function(Product) onGenerateQr;
  final void Function(Product) onEditProduct;
  final void Function(Product) onDeleteProduct;

  const _CatalogContentList({
    required this.isSearching,
    required this.totalCount,
    required this.showcaseCount,
    required this.criticalCount,
    required this.hiddenCount,
    required this.searchQuery,
    required this.activeFilter,
    required this.categories,
    required this.selectedCategoryId,
    required this.onFilterChanged,
    required this.onSearchChanged,
    required this.onCategoryChanged,
    required this.onClearFilters,
    required this.products,
    required this.onToggleShowcase,
    required this.onToggleAvailability,
    required this.onToggleBackorder,
    required this.onQuickPickImage,
    required this.onPreviewProduct,
    required this.onGenerateQr,
    required this.onEditProduct,
    required this.onDeleteProduct,
  });

  @override
  Widget build(BuildContext context) {
    // Si no hay productos, totalItems = 2 (index 0 = cabecera, index 1 = estado vacío).
    // Si hay N productos, totalItems = N + 1 (index 0 = cabecera, index 1..N = tarjetas).
    final totalItems = products.isEmpty ? 2 : products.length + 1;

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      // 88px de padding inferior para que el botón flotante "+ Nuevo Producto" no tape la última tarjeta
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 88),
      itemCount: totalItems,
      itemBuilder: (context, index) {
        // ---------------------------------------------------------------------
        // ÍNDICE 0: SECCIÓN SUPERIOR DE CABECERA (Métricas + Buscador)
        // ---------------------------------------------------------------------
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // COMPONENTE A: Métricas numéricas superiores (Total, Vitrina, Críticos, Ocultos)
              // <!> Si deseas quitar las cajitas superiores de números, comenta este widget:
              MetricsHeader(
                totalCount: totalCount,
                showcaseCount: showcaseCount,
                criticalCount: criticalCount,
                hiddenCount: hiddenCount,
              ),
              const SizedBox(height: 16),

              // COMPONENTE B: Barra de búsqueda, filtro por categorías y chips de estado
              // <!> Si deseas quitar el buscador o los chips, comenta este widget:
              SearchAndFilters(
                searchQuery: searchQuery,
                selectedFilter: activeFilter,
                categories: categories,
                selectedCategoryId: selectedCategoryId,
                onFilterChanged: onFilterChanged,
                onSearch: onSearchChanged,
                onCategoryChanged: onCategoryChanged,
                onClearFilters: onClearFilters,
              ),

              // COMPONENTE C: Barrita de carga cuando escribe en el buscador
              if (isSearching)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              const SizedBox(height: 12),
            ],
          );
        }

        // ---------------------------------------------------------------------
        // ÍNDICE > 0: LISTADO DE PRODUCTOS O ESTADO VACÍO
        // ---------------------------------------------------------------------
        // Caso A: No hay coincidencias para la búsqueda actual
        if (products.isEmpty) {
          return const _CatalogEmptyState();
        }

        // Caso B: Renderizar la tarjeta del producto correspondiente a este índice
        // Se resta 1 porque el índice 0 fue ocupado por la cabecera.
        final product = products[index - 1];

        // COMPONENTE D: Tarjeta individual del producto (Foto, Nombre, Precio, Switches y Botones)
        return ProductCardItem(
          key: ValueKey(product.id),
          product: product,
          onToggleShowcase: (val) => onToggleShowcase(product, val),
          onToggleAvailability: () => onToggleAvailability(product),
          onToggleBackorder: (val) => onToggleBackorder(product, val),
          onQuickPickImage: (src) => onQuickPickImage(product, src),
          onPreview: () => onPreviewProduct(product),
          onGenerateQr: () => onGenerateQr(product),
          onEdit: () => onEditProduct(product),
          onDelete: () => onDeleteProduct(product),
        );
      },
    );
  }
}

// =============================================================================
// SUBCOMPONENTES AUXILIARES: ESTADOS VACÍO, CARGANDO Y ERROR
// =============================================================================

/// Estado visual informativo cuando un filtro o búsqueda arroja 0 resultados.
class _CatalogEmptyState extends StatelessWidget {
  const _CatalogEmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64.0, horizontal: 24.0),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 64,
              color: colorScheme.outlineVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'No se encontraron productos',
              style: theme.textTheme.titleSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Prueba con otros términos, cambia de categoría o crea un nuevo ítem.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.outline,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Estado visual mientras descarga los datos de la API.
class _CatalogLoadingState extends StatelessWidget {
  const _CatalogLoadingState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Cargando catálogo desde el servidor...'),
        ],
      ),
    );
  }
}

/// Estado visual cuando la conexión con FastAPI falla, con botón de reintento.
class _CatalogErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _CatalogErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24.0),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight - 48),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_off_rounded,
                    size: 64,
                    color: colorScheme.error,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Error de Conexión',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}