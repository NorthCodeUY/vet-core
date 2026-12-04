// apps/admin-portal/lib/screens/catalog_handler.dart
// =============================================================================
// CAPA LÓGICA Y CONTROLADOR DE ESTADO: CATÁLOGO Y VITRINA (HANDLER)
// =============================================================================
// Este archivo representa el CEREBRO del catálogo (State Controller):
// - NO define la apariencia visual (eso es responsabilidad exclusiva de CatalogScreen).
// - Orquesta las consultas HTTP contra FastAPI mediante 'ProductRepository'.
// - Mantiene el estado reactivo: carga inicial, búsqueda con debounce y filtrado.
// - Aplica mutaciones optimistas en memoria con rollback ante fallos de red.
// - Conecta subflujos: subida rápida de foto, modal de QR y vista previa de tienda.

import 'dart:async';
import 'dart:typed_data'; // Provee 'Uint8List' para validación de bytes en fotos rápidas
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:admin_portal/models/product/product.dart';
import 'package:admin_portal/repositories/product_repository.dart';
import 'package:admin_portal/screens/product_form/product_form_handler.dart';
import 'package:admin_portal/widgets/product_qr_dialog.dart';
import 'package:admin_portal/widgets/product_store_preview_dialog.dart';
import 'catalog_screen.dart';

/// Controlador de Estado (`Handler`) para el Catálogo y Vitrina de productos.
class CatalogHandler extends StatefulWidget {
  const CatalogHandler({super.key});

  @override
  State<CatalogHandler> createState() => _CatalogHandlerState();
}

class _CatalogHandlerState extends State<CatalogHandler> {
  // ===========================================================================
  // 1. REPOSITORIOS Y CONTROLADORES EXTERNOS
  // ===========================================================================

  /// Repositorio desacoplado para todas las operaciones REST de productos y categorías.
  final ProductRepository _productRepository = ProductRepository();

  /// Selector de imágenes para la acción rápida de cambiar foto desde la tarjeta.
  final ImagePicker _quickImagePicker = ImagePicker();

  // ===========================================================================
  // 2. ESTADO REACTIVO DEL CATÁLOGO (Memoria de Sesión)
  // ===========================================================================

  /// Colección maestra de productos traída del backend.
  List<Product> _products = [];

  /// Catálogo de categorías disponibles para el dropdown de filtrado.
  List<Category> _categories = [];

  /// `true` solo en la primera carga (muestra spinner a pantalla completa).
  bool _isLoading = true;

  /// `true` mientras el usuario tipea y se ejecuta una búsqueda en segundo plano.
  /// Mantiene las tarjetas visibles y muestra solo una barra delgada de progreso.
  bool _isSearching = false;

  /// Contiene el mensaje de error si falla la comunicación con FastAPI.
  String? _errorMessage;

  /// Filtro activo de segmentación local ('all', 'showcase', 'critical', 'hidden', etc.).
  String _activeFilter = 'all';

  /// Texto tipeado actualmente en la barra de búsqueda.
  String _searchQuery = '';

  /// ID de categoría seleccionada en el filtro ('null' representa "todas").
  int? _selectedCategoryId;

  /// Temporizador para pausar la petición 380 ms tras cada tecla (debounce).
  Timer? _searchDebounce;

  /// Contador incremental que invalida respuestas lentas de peticiones viejas.
  int _requestSerial = 0;

  // ===========================================================================
  // 3. CICLO DE VIDA (INICIALIZACIÓN Y LIMPIEZA)
  // ===========================================================================

  @override
  void initState() {
    super.initState();
    // 1. Carga categorías para poblar el dropdown superior
    _loadCategories();
    // 2. Carga los primeros productos del inventario
    _fetchProducts();
  }

  @override
  void dispose() {
    // Cancela cualquier timer pendiente de búsqueda para evitar fugas de memoria
    _searchDebounce?.cancel();
    super.dispose();
  }

  // ===========================================================================
  // 4. CONSULTAS HTTP Y BÚSQUEDA EN FASTAPI
  // ===========================================================================

  /// Determina si hay texto o categoría activa que ameriten consultar el endpoint de filtrado.
  bool get _hasServerFilters =>
      _searchQuery.trim().isNotEmpty || _selectedCategoryId != null;

  /// Consulta `GET /api/categorias` para llenar el selector superior.
  Future<void> _loadCategories() async {
    try {
      final cats = await _productRepository.getCategories();
      if (!mounted) return;
      setState(() => _categories = cats);
    } catch (_) {
      // Respaldo silencioso: si falla la ruta de categorías, se infieren luego del catálogo.
    }
  }

  /// Abre la pantalla maestra de alta o edición de producto y recarga al volver.
  Future<void> _openProductForm({Product? product}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProductFormHandler(productToEdit: product),
      ),
    );
    // Si guardó cambios exitosamente, refresca el catálogo conservando los filtros activos
    if (saved == true && mounted) {
      await _fetchProducts(isBackgroundSearch: _hasServerFilters);
    }
  }

  /// Obtiene productos desde el backend:
  /// - Si hay búsqueda o categoría: consulta `GET /api/productos/admin/filtrados`.
  /// - Si no hay filtros: consulta `GET /api/productos/admin/listado`.
  Future<void> _fetchProducts({bool isBackgroundSearch = false}) async {
    final currentSerial = ++_requestSerial;

    setState(() {
      if (isBackgroundSearch && _products.isNotEmpty) {
        _isSearching = true;
      } else {
        _isLoading = true;
      }
      _errorMessage = null;
    });

    try {
      final data = _hasServerFilters
          ? await _productRepository.searchAdminProducts(
              search: _searchQuery,
              categoryId: _selectedCategoryId,
            )
          : await _productRepository.getProducts();

      // Si el widget se desmontó o llegó una respuesta vieja, descarta el resultado
      if (!mounted || currentSerial != _requestSerial) return;

      // Respaldo de categorías inferidas si el endpoint dedicado no respondió antes
      if (_categories.isEmpty) {
        final inferred = <int, Category>{};
        for (final p in data) {
          if (p.category != null) {
            inferred[p.category!.id] = p.category!;
          }
        }
        _categories = inferred.values.toList()
          ..sort((a, b) => a.name.compareTo(b.name));
      }

      if (kDebugMode) {
        final withImages = data.where((p) => p.images.isNotEmpty).length;
        debugPrint(
          '📦 Catálogo recibido: ${data.length} productos | Con foto: $withImages',
        );
      }

      setState(() {
        _products = data;
        _isLoading = false;
        _isSearching = false;
      });
    } catch (e, stack) {
      if (!mounted || currentSerial != _requestSerial) return;
      if (kDebugMode) {
        debugPrint('❌ Error en _fetchProducts: $e\n$stack');
      }
      setState(() {
        _isLoading = false;
        _isSearching = false;
        if (isBackgroundSearch && _products.isNotEmpty) {
          _showErrorSnackBar(_cleanExceptionMessage(e));
        } else {
          _errorMessage = _cleanExceptionMessage(e);
        }
      });
    }
  }

  // ===========================================================================
  // 5. EVENTOS DE BÚSQUEDA Y FILTRADO (DEBOUNCE)
  // ===========================================================================

  /// Aplica un debounce de 380 ms para no disparar peticiones HTTP en cada letra.
  void _onSearchChanged(String query) {
    setState(() => _searchQuery = query);
    _searchDebounce?.cancel();

    _searchDebounce = Timer(const Duration(milliseconds: 380), () {
      if (!mounted) return;
      _fetchProducts(isBackgroundSearch: true);
    });
  }

  /// Cambia la categoría seleccionada y consulta inmediatamente a FastAPI.
  void _onCategoryChanged(int? categoryId) {
    _searchDebounce?.cancel();
    setState(() => _selectedCategoryId = categoryId);
    _fetchProducts(isBackgroundSearch: true);
  }

  /// Limpia los campos de búsqueda y restablece el listado completo.
  void _onClearFilters() {
    _searchDebounce?.cancel();
    setState(() {
      _searchQuery = '';
      _selectedCategoryId = null;
      _activeFilter = 'all';
    });
    _fetchProducts(isBackgroundSearch: true);
  }

  // ===========================================================================
  // 6. MUTACIONES RÁPIDAS (OPTIMISTAS CON ROLLBACK ANTE ERROR)
  // ===========================================================================

  /// Conmuta la visibilidad pública en vitrina ('prod_visible').
  Future<void> _handleToggleShowcase(Product product, bool isVisible) async {
    final targetIndex = _products.indexWhere((p) => p.id == product.id);
    if (targetIndex == -1) return;

    // Actualización optimista: cambia en pantalla antes de esperar la respuesta HTTP
    final original = _products[targetIndex];
    setState(() {
      _products[targetIndex] = original.copyWith(isVisibleInShowcase: isVisible);
    });

    try {
      await _productRepository.toggleShowcaseVisibility(
        productId: product.id,
        isVisible: isVisible,
      );
      if (mounted) {
        await _fetchProducts(isBackgroundSearch: true);
      }
    } catch (e) {
      // Rollback: Si falló la red, vuelve al valor anterior
      if (!mounted) return;
      setState(() => _products[targetIndex] = original);
      _showErrorSnackBar('Error al cambiar vitrina: ${_cleanExceptionMessage(e)}');
    }
  }

  /// Alterna la disponibilidad comercial ('prod_disponible').
  Future<void> _handleToggleAvailability(Product product) async {
    final targetIndex = _products.indexWhere((p) => p.id == product.id);
    if (targetIndex == -1) return;

    final original = _products[targetIndex];
    final updated = original.copyWith(isAvailable: !original.isAvailable);
    setState(() => _products[targetIndex] = updated);

    try {
      final persisted = await _productRepository.updateProduct(
        productId: product.id,
        product: updated,
      );
      if (!mounted) return;
      setState(() => _products[targetIndex] = persisted);
    } catch (e) {
      if (!mounted) return;
      setState(() => _products[targetIndex] = original);
      _showErrorSnackBar(
        'Error al actualizar disponibilidad: ${_cleanExceptionMessage(e)}',
      );
    }
  }

  /// Alterna el permiso de venta por encargo sin stock ('prod_per_sin_stock').
  Future<void> _handleToggleBackorder(Product product, bool allowBackorder) async {
    final targetIndex = _products.indexWhere((p) => p.id == product.id);
    if (targetIndex == -1) return;

    final original = _products[targetIndex];
    final updated = original.copyWith(allowBackorder: allowBackorder);
    setState(() => _products[targetIndex] = updated);

    try {
      final persisted = await _productRepository.updateProduct(
        productId: product.id,
        product: updated,
      );
      if (!mounted) return;
      setState(() => _products[targetIndex] = persisted);
    } catch (e) {
      if (!mounted) return;
      setState(() => _products[targetIndex] = original);
      _showErrorSnackBar(
        'Error al actualizar encargo: ${_cleanExceptionMessage(e)}',
      );
    }
  }

  /// Sube una foto directamente a Cloudflare R2 y la fija como portada del producto.
  Future<void> _handleQuickPickImage(Product product, ImageSource source) async {
    try {
      final picked = await _quickImagePicker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) return;

      final bytes = await picked.readAsBytes();
      const maxBytes = 5 * 1024 * 1024;
      if (bytes.lengthInBytes > maxBytes) {
        _showErrorSnackBar('La imagen supera el máximo permitido de 5 MB.');
        return;
      }

      // Valida la firma binaria real (magic bytes) para no enviar octet-stream corrupto
      final detected = _detectQuickImageFormat(
        bytes: bytes,
        fallbackMime: picked.mimeType,
        fallbackName: picked.name,
      );
      if (detected == null) {
        _showErrorSnackBar(
          'Formato no soportado. Selecciona una imagen JPG, PNG o WEBP.',
        );
        return;
      }

      final filename = picked.name.trim().isNotEmpty
          ? picked.name.trim()
          : 'producto_${product.id}.${detected.ext}';

      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('Subiendo foto a Cloudflare R2...'),
        ),
      );

      final uploadedUrl = await _productRepository.uploadProductImage(
        bytes: bytes,
        filename: filename,
        mimeType: detected.mime,
      );

      // Agrega la foto al inicio (índice 0) marcada como principal
      final nextImages = <ProductImage>[
        ProductImage(id: 0, url: uploadedUrl, isFeatured: true),
        ...product.images.map(
          (img) => ProductImage(id: img.id, url: img.url, isFeatured: false),
        ),
      ];

      final persisted = await _productRepository.updateProduct(
        productId: product.id,
        product: product.copyWith(images: nextImages),
      );

      if (!mounted) return;
      final targetIndex = _products.indexWhere((p) => p.id == product.id);
      if (targetIndex != -1) {
        setState(() => _products[targetIndex] = persisted);
      }

      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        const SnackBar(content: Text('Foto principal actualizada con éxito.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      _showErrorSnackBar(
        'No se pudo actualizar la foto: ${_cleanExceptionMessage(e)}',
      );
    }
  }

  /// Detecta el tipo MIME real mediante números mágicos binarios en memoria.
  ({String mime, String ext})? _detectQuickImageFormat({
    required Uint8List bytes,
    String? fallbackMime,
    String? fallbackName,
  }) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return (mime: 'image/jpeg', ext: 'jpg');
    }
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return (mime: 'image/png', ext: 'png');
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return (mime: 'image/webp', ext: 'webp');
    }

    final mime = fallbackMime?.toLowerCase().trim();
    if (mime == 'image/jpeg' || mime == 'image/jpg') {
      return (mime: 'image/jpeg', ext: 'jpg');
    }
    if (mime == 'image/png') return (mime: 'image/png', ext: 'png');
    if (mime == 'image/webp') return (mime: 'image/webp', ext: 'webp');

    final lowerName = fallbackName?.toLowerCase() ?? '';
    if (lowerName.endsWith('.jpg') || lowerName.endsWith('.jpeg')) {
      return (mime: 'image/jpeg', ext: 'jpg');
    }
    if (lowerName.endsWith('.png')) return (mime: 'image/png', ext: 'png');
    if (lowerName.endsWith('.webp')) return (mime: 'image/webp', ext: 'webp');

    return null;
  }


  // ===========================================================================
  // 7. SEGMENTACIÓN LOCAL Y HELPERS
  // ===========================================================================

  /// Filtra localmente la lista según el chip de estado activo.
  List<Product> _getFilteredProducts() {
    return _products.where((p) {
      return switch (_activeFilter) {
        'with_photo' => p.images.isNotEmpty,
        'showcase' => p.isVisibleInShowcase,
        'critical' => p.isCriticalStock,
        'out_of_stock' => p.totalStock <= 0,
        'hidden' => !p.isVisibleInShowcase,
        'inactive' => !p.isActive,
        _ => true,
      };
    }).toList();
  }










// <!> Diálogo con dos opciones: Desactivar (Baja lógica) o Eliminar definitivamente de la BD
  Future<bool?> _showDeleteConfirmationDialog(Product product, {required bool permanent}) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          permanent ? Icons.delete_forever_rounded : Icons.pause_circle_outline_rounded,
          color: colorScheme.error,
          size: 38,
        ),
        title: Text(permanent ? '¿Eliminar definitivamente?' : 'Dar de baja (desactivar)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                text: permanent
                    ? 'Estás a punto de borrar de la base de datos a '
                    : 'Vas a desactivar a ',
                children: [
                  TextSpan(
                    text: '"${product.name}"',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  TextSpan(
                    text: permanent
                        ? '. Esta acción NO se puede deshacer.'
                        : ' del catálogo público.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colorScheme.errorContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 16, color: colorScheme.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      permanent
                          ? 'Se eliminarán sus variantes, fotos y registros asociados. Solo se permite porque nunca tuvo ventas registradas.'
                          : 'El producto pasará a estado Inactivo (prod_activo = False) y no será visible en la vitrina web, pero conservará su historial.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onErrorContainer,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
            ),
            icon: Icon(permanent ? Icons.delete_forever : Icons.power_settings_new, size: 18),
            label: Text(permanent ? 'Eliminar de la BD' : 'Desactivar'),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
  }

  // <!> Despliega opciones al tocar Eliminar: Desactivar siempre, o Borrado Físico si canDelete == true
  Future<void> _handleDeleteProduct(Product product) async {
    final colorScheme = Theme.of(context).colorScheme;

    // Selector de acción en modal táctil
    final selectedMode = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gestión de retiro: "${product.name}"',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: Icon(Icons.pause_circle_outline, color: colorScheme.primary),
                  title: const Text('Dar de baja (Desactivar)'),
                  subtitle: const Text('Oculta el producto de vitrina manteniendo su historial'),
                  onTap: () => Navigator.pop(sheetCtx, 'soft'),
                ),
                ListTile(
                  enabled: product.canDelete,
                  leading: Icon(
                    Icons.delete_forever_outlined,
                    color: product.canDelete ? colorScheme.error : colorScheme.outline,
                  ),
                  title: Text(
                    'Eliminar definitivamente de la BD',
                    style: TextStyle(
                      color: product.canDelete ? colorScheme.error : colorScheme.outline,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    product.canDelete
                        ? 'Borra el registro físico (válido porque no tiene pedidos/ventas)'
                        : (product.nonDeletableReason ??
                            'Bloqueado: el producto posee pedidos o movimientos registrados'),
                  ),
                  onTap: product.canDelete ? () => Navigator.pop(sheetCtx, 'hard') : null,
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selectedMode == null || !mounted) return;

    final isPermanent = selectedMode == 'hard';
    final confirmed = await _showDeleteConfirmationDialog(product, permanent: isPermanent);
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colorScheme.onInverseSurface,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isPermanent
                    ? 'Borrando "${product.name}" de la BD...'
                    : 'Desactivando "${product.name}"...',
              ),
            ),
          ],
        ),
      ),
    );

    try {
      final result = await _productRepository.deleteProduct(
        product.id,
        permanent: isPermanent,
      );

      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: isPermanent ? colorScheme.error : colorScheme.primary,
          content: Text(result.message),
        ),
      );

      if (isPermanent) {
        // En borrado físico se remueve inmediatamente de la lista local
        setState(() {
          _products.removeWhere((p) => p.id == product.id);
        });
      } else {
        // En baja lógica se actualizan los flags en memoria
        final idx = _products.indexWhere((p) => p.id == product.id);
        if (idx != -1) {
          setState(() {
            _products[idx] = _products[idx].copyWith(
              isActive: false,
              isVisibleInShowcase: false,
              isAvailable: false,
            );
          });
        }
      }

      // Sincroniza contra el backend en segundo plano
      await _fetchProducts(isBackgroundSearch: true);
    } catch (e) {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      // Si dio 409 Conflict o error de red, muestra el mensaje exacto y refresca
      _showErrorSnackBar(_cleanExceptionMessage(e));
      await _fetchProducts(isBackgroundSearch: true);
    }
  }


  /// Ejecuta la baja lógica del producto ('prod_activo = False' en PostgreSQL).
  // Future<void> _handleDeleteProduct(Product product) async {
  //   final confirm = await _showDeleteConfirmationDialog(product);
  //   if (confirm != true || !mounted) return;

  //   final colorScheme = Theme.of(context).colorScheme;
  //   final messenger = ScaffoldMessenger.of(context);

  //   messenger.showSnackBar(
  //     SnackBar(
  //       duration: const Duration(seconds: 2),
  //       content: Row(
  //         children: [
  //           SizedBox(
  //             width: 16,
  //             height: 16,
  //             child: CircularProgressIndicator(
  //               strokeWidth: 2,
  //               color: colorScheme.onInverseSurface,
  //             ),
  //           ),
  //           const SizedBox(width: 12),
  //           Expanded(child: Text('Dando de baja "${product.name}"...')),
  //         ],
  //       ),
  //     ),
  //   );

  //   try {
  //     await _productRepository.softDeleteProduct(product.id);
  //     if (!mounted) return;
  //     messenger.hideCurrentSnackBar();
  //     messenger.showSnackBar(
  //       SnackBar(
  //         backgroundColor: colorScheme.primary,
  //         content: Text('Producto "${product.name}" dado de baja correctamente.'),
  //       ),
  //     );
  //     await _fetchProducts(isBackgroundSearch: true);
  //   } catch (e) {
  //     if (!mounted) return;
  //     messenger.hideCurrentSnackBar();
  //     _showErrorSnackBar(
  //       'Error al dar de baja el producto: ${_cleanExceptionMessage(e)}',
  //     );
  //   }
  // }




  /// Diálogo modal de confirmación antes de dar de baja un producto.
  // Future<bool?> _showDeleteConfirmationDialog(Product product) {
  //   final theme = Theme.of(context);
  //   final colorScheme = theme.colorScheme;

  //   return showDialog<bool>(
  //     context: context,
  //     builder: (ctx) => AlertDialog(
  //       icon: Icon(
  //         Icons.delete_sweep_outlined,
  //         color: colorScheme.error,
  //         size: 36,
  //       ),
  //       title: const Text('Dar de baja producto'),
  //       content: Column(
  //         mainAxisSize: MainAxisSize.min,
  //         crossAxisAlignment: CrossAxisAlignment.start,
  //         children: [
  //           Text.rich(
  //             TextSpan(
  //               text: '¿Confirmas la baja de ',
  //               children: [
  //                 TextSpan(
  //                   text: '"${product.name}"',
  //                   style: const TextStyle(fontWeight: FontWeight.bold),
  //                 ),
  //                 const TextSpan(text: '?'),
  //               ],
  //             ),
  //           ),
  //           const SizedBox(height: 10),
  //           Container(
  //             padding: const EdgeInsets.all(8),
  //             decoration: BoxDecoration(
  //               color: colorScheme.errorContainer.withValues(alpha: 0.3),
  //               borderRadius: BorderRadius.circular(8),
  //             ),
  //             child: Row(
  //               children: [
  //                 Icon(Icons.info_outline, size: 16, color: colorScheme.error),
  //                 const SizedBox(width: 8),
  //                 Expanded(
  //                   child: Text(
  //                     'El producto se marcará como inactivo (prod_activo = False) en la base de datos y dejará de exhibirse en vitrina.',
  //                     style: theme.textTheme.bodySmall?.copyWith(
  //                       color: colorScheme.onErrorContainer,
  //                       fontSize: 11,
  //                     ),
  //                   ),
  //                 ),
  //               ],
  //             ),
  //           ),
  //         ],
  //       ),
  //       actions: [
  //         TextButton(
  //           onPressed: () => Navigator.pop(ctx, false),
  //           child: const Text('Cancelar'),
  //         ),
  //         FilledButton.icon(
  //           style: FilledButton.styleFrom(
  //             backgroundColor: colorScheme.error,
  //             foregroundColor: colorScheme.onError,
  //           ),
  //           icon: const Icon(Icons.delete_outline, size: 18),
  //           label: const Text('Confirmar Baja'),
  //           onPressed: () => Navigator.pop(ctx, true),
  //         ),
  //       ],
  //     ),
  //   );
  // }












  String _cleanExceptionMessage(Object error) =>
      error.toString().replaceFirst('Exception: ', '').trim();

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  // ===========================================================================
  // 8. ENSAMBLE DE LA VISTA DECLARATIVA (PASA EL ESTADO A CATALOGSCREEN)
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return CatalogScreen(
      // 1. Estado de carga y datos
      isLoading: _isLoading,
      isSearching: _isSearching,
      errorMessage: _errorMessage,
      products: _getFilteredProducts(),

      // 2. Métricas numéricas calculadas en memoria
      totalCount: _products.length,
      showcaseCount: _products.where((p) => p.isVisibleInShowcase).length,
      criticalCount: _products.where((p) => p.isCriticalStock).length,
      hiddenCount: _products.where((p) => !p.isVisibleInShowcase).length,

      // 3. Búsqueda y filtros activos
      searchQuery: _searchQuery,
      activeFilter: _activeFilter,
      categories: _categories,
      selectedCategoryId: _selectedCategoryId,
      onFilterChanged: (f) => setState(() => _activeFilter = f),
      onSearchChanged: _onSearchChanged,
      onCategoryChanged: _onCategoryChanged,
      onClearFilters: _onClearFilters,

      // 4. Conexión de callbacks hacia la UI
      onRefresh: () => _fetchProducts(isBackgroundSearch: _hasServerFilters),
      onToggleShowcase: _handleToggleShowcase,
      onToggleAvailability: _handleToggleAvailability,
      onToggleBackorder: _handleToggleBackorder,
      onQuickPickImage: _handleQuickPickImage,
      onPreviewProduct: (p) => ProductStorePreviewDialog.show(context, product: p),
      onGenerateQr: (p) => ProductQrDialog.show(
        context,
        product: p,
        repository: _productRepository,
      ),
      onEditProduct: (p) => _openProductForm(product: p),
      onDeleteProduct: _handleDeleteProduct,
      onCreateProduct: () => _openProductForm(),
    );
  }
}