// apps/admin-portal/lib/screens/product_form/product_form_handler.dart
// Propósito: Orquestar estado del formulario maestro de producto, categorías CRUD/orden,
// subcategorías, variantes (SKUs) con historial, captura/subida de imágenes a R2 y POST/PUT.

import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:admin_portal/models/product/product.dart';
import 'package:admin_portal/repositories/product_repository.dart';
import 'package:admin_portal/repositories/subcategory_repository.dart';
import 'package:admin_portal/screens/product_form/widgets/camera_capture_dialog.dart';
import 'package:admin_portal/screens/product_form/widgets/categories_manager_dialog.dart';
import 'package:admin_portal/screens/product_form/widgets/subcategory_form_dialog.dart';
import 'package:admin_portal/screens/product_form/widgets/variant_form_dialog.dart';
import 'package:admin_portal/screens/product_form/widgets/image_cropper_dialog.dart';



import 'package:admin_portal/config/tenant_config.dart';
import 'package:admin_portal/repositories/ai_assistant_repository.dart';
import 'package:admin_portal/screens/product_form/widgets/product_ai_suggest_sheet.dart';

import 'product_form_screen.dart';

/// Controlador de estado (`Handler`) para el alta y edición integral de un [Product].
///
/// Separa completamente la lógica de negocio de la UI pura ([ProductFormScreen]):
/// - Precarga campos cuando recibe [productToEdit] (`PUT`) o inicializa valores base (`POST`).
/// - Hidrata categorías desde `GET /api/categorias` y permite crear/editar/reordenar/eliminar.
/// - Hidrata subcategorías desde `GET /api/subcategorias` y permite crear nuevas en vivo.
/// - Hidrata historial de variantes del tenant para evitar duplicidad de nombres en SKUs.
/// - Calcula el margen comercial de forma reactiva ante cambios de precio/costo.
/// - Captura fotos desde cámara nativa (Mobile) o WebRTC (Web/Webcam) y galería,
///   valida formato real (`JPG`/`PNG`/`WEBP` <= 5 MB), las sube a Cloudflare R2
///   (`POST /api/productos/upload-imagen`) y envía `"imagenes": List<String>` al guardar.
class ProductFormHandler extends StatefulWidget {
  /// Producto existente a editar; si es `null`, el formulario opera en modo creación.
  final Product? productToEdit;

  /// Crea el controlador del formulario [ProductFormHandler].
  const ProductFormHandler({super.key, this.productToEdit});

  @override
  State<ProductFormHandler> createState() => _ProductFormHandlerState();
}

/// Representa un ítem dentro de la galería en edición.
///
/// Unifica en una sola lista ordenada:
/// - **Entradas remotas:** URLs ya persistidas en Cloudflare R2 (`isLocal == false`).
/// - **Entradas locales:** Bytes seleccionados en el dispositivo pendientes de subir (`isLocal == true`).
class _PendingImageEntry {
  /// URL remota (`https://...`) o Data URI local (`data:image/...;base64,...`) para preview.
  final String previewSource;

  /// Bytes crudos de la imagen local; es `null` cuando ya existe en Cloudflare R2.
  final Uint8List? localBytes;

  /// Nombre del archivo enviado en el campo `file` del `multipart/form-data`.
  final String? filename;

  /// Tipo MIME validado (`image/jpeg`, `image/png` o `image/webp`).
  final String? mimeType;

  const _PendingImageEntry._({
    required this.previewSource,
    this.localBytes,
    this.filename,
    this.mimeType,
  });

  /// Crea una referencia a una imagen ya almacenada en Cloudflare R2.
  factory _PendingImageEntry.remote(String url) =>
      _PendingImageEntry._(previewSource: url.trim());

  /// Crea una referencia a una imagen local pendiente de subida.
  factory _PendingImageEntry.local({
    required String dataUri,
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) =>
      _PendingImageEntry._(
        previewSource: dataUri,
        localBytes: bytes,
        filename: filename,
        mimeType: mimeType,
      );

  /// Retorna `true` si la imagen aún debe subirse al endpoint `/api/productos/upload-imagen`.
  bool get isLocal => localBytes != null;
}

class _ProductFormHandlerState extends State<ProductFormHandler> {
  // ===========================================================================
  // 1. DEPENDENCIAS Y CONTROLADORES DE TEXTO
  // ===========================================================================

  final _formKey = GlobalKey<FormState>();

  final _productRepository = ProductRepository();
  final _subcategoryRepository = SubcategoryRepository();
  final _imagePicker = ImagePicker();

  final _aiRepository = AiAssistantRepository();
    bool _hasAiAssistant = true;
    String _businessType = 'standard';



  late final TextEditingController _nameController;
  late final TextEditingController _barcodeController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _salePriceController;
  late final TextEditingController _costPriceController;
  late final TextEditingController _stockController;
  late final TextEditingController _minStockController;

  // ===========================================================================
  // 2. ESTADO REACTIVO DEL FORMULARIO
  // ===========================================================================

  bool _isSubmitting = false;
  int? _selectedCategoryId;
  late List<Category> _categories;

  List<Subcategory> _availableSubcategories = [];
  final List<int> _selectedSubcategoryIds = [];
  bool _isLoadingSubcategories = false;

  /// Lista mutable ordenada que respalda la galería; el índice `0` será la portada.
  final List<_PendingImageEntry> _galleryEntries = [];

  double _marginPercentage = 0.0;
  bool _isVisible = true;
  bool _isAvailable = true;
  bool _onlyVariants = false;
  bool _allowBackorder = false;

  List<ProductVariant> _variants = [];
  List<ProductVariant> _variantHistory = [];

  /// Proyección inmutable de la galería actual consumida por [ProductFormScreen].
  List<_PendingImageEntry> get galleryEntries =>
      List.unmodifiable(_galleryEntries);

  // ===========================================================================
  // 3. CICLO DE VIDA (INICIALIZACIÓN Y LIMPIEZA)
  // ===========================================================================

  @override
  void initState() {
    super.initState();
    final product = widget.productToEdit;

    _initCategoryCatalog(product);
    _initTextControllers(product);
    if (product != null) {
      _hydrateProductState(product);
    }

    // Calcula el margen inicial sin disparar setState() durante initState().
    _marginPercentage = _computeMarginPercentage();
    _salePriceController.addListener(_calculateMargin);
    _costPriceController.addListener(_calculateMargin);

    _loadTenantFlags();


    // Carga asíncrona de categorías, subcategorías e historial de variantes desde FastAPI.
    _loadCategories();
    _loadSubcategories();
    _loadVariantHistory();
  }

  @override
  void dispose() {
    _salePriceController.removeListener(_calculateMargin);
    _costPriceController.removeListener(_calculateMargin);
    _nameController.dispose();
    _barcodeController.dispose();
    _descriptionController.dispose();
    _salePriceController.dispose();
    _costPriceController.dispose();
    _stockController.dispose();
    _minStockController.dispose();
    super.dispose();
  }

  /// Inicializa el estado de categorías sin listas hardcodeadas; solo conserva
  /// temporalmente la categoría del producto en edición mientras responde GET /api/categorias.
  void _initCategoryCatalog(Product? product) {
    _categories = [
      if (product != null)
        product.category ??
            Category(
              id: product.categoryId,
              name: 'Categoría #${product.categoryId}',
            ),
    ];

    _selectedCategoryId = product?.categoryId;
  }

  /// Inicializa los controladores de texto con los valores del producto o valores por defecto.
  void _initTextControllers(Product? product) {
    _nameController = TextEditingController(text: product?.name ?? '');
    _barcodeController = TextEditingController(text: product?.barcode ?? '');
    _descriptionController =
        TextEditingController(text: product?.description ?? '');
    _salePriceController = TextEditingController(
      text: product != null ? product.salePrice.toStringAsFixed(0) : '',
    );
    _costPriceController = TextEditingController(
      text: product?.costPrice != null
          ? product!.costPrice!.toStringAsFixed(0)
          : '',
    );
    _stockController =
        TextEditingController(text: product?.stock.toString() ?? '1');
    _minStockController =
        TextEditingController(text: product?.minStock?.toString() ?? '5');
  }

  /// Precarga banderas de vitrina, galería (portada primero), variantes y subcategorías.
  void _hydrateProductState(Product product) {
    _isVisible = product.isVisibleInShowcase;
    _isAvailable = product.isAvailable;
    _onlyVariants = product.onlyVariants;
    _allowBackorder = product.allowBackorder;

    // Ubica la imagen marcada como `img_principal` al inicio (índice 0) para mantenerla al editar.
    final sortedImages = [...product.images]
      ..sort((a, b) => (b.isFeatured ? 1 : 0).compareTo(a.isFeatured ? 1 : 0));

    _galleryEntries.addAll(
      sortedImages
          .where((img) => img.url.trim().isNotEmpty)
          .map((img) => _PendingImageEntry.remote(img.url)),
    );

    _variants = List.from(product.variants);
    _selectedSubcategoryIds.addAll(product.subcategories.map((s) => s.id));
  }









/// Lee feature flags del tenant activo (Zero Hardcoding) para habilitar o ocultar IA.
  Future<void> _loadTenantFlags() async {
    try {
      final config = await TenantConfig.loadFromAssets();
      if (!mounted) return;
      setState(() {
        _hasAiAssistant = config.features.hasAiAssistant;
        _businessType = config.businessType;
      });
    } catch (_) {
      // Resiliencia: Si falla la lectura asíncrona, mantenemos el valor por defecto en true
      if (!mounted) return;
      setState(() => _hasAiAssistant = true);
    }
  }































  // Abre el modal ✨ IA usando datos parciales actuales (sin enviar costo confidencial).
 
 
 
 
 
 //  Envía tanto el nombre borrador como la descripción/detalle ya tipeados
  Future<void> _openAiSuggestSheet() async {
    final selectedCategoryName = _categories
        .where((c) => c.id == _selectedCategoryId)
        .map((c) => c.name)
        .firstOrNull;

    final selectedSubNames = _availableSubcategories
        .where((s) => _selectedSubcategoryIds.contains(s.id))
        .map((s) => s.name)
        .toList(growable: false);

    final applied = await ProductAiSuggestSheet.show(
      context,
      initialDraftName: _nameController.text,
      onRequestSuggestion: (extraInstruction) {
        return _aiRepository.suggestProduct(
          partialName: _nameController.text,
          draftDescription: _descriptionController.text, // <!> Enviar detalle actual
          categoryName: selectedCategoryName,
          subcategories: selectedSubNames,
          salePrice: double.tryParse(_salePriceController.text),
          businessType: _businessType,
          extraInstruction: extraInstruction,
        );
      },
    );

    if (applied == null || !mounted) return;

    setState(() {
      if (applied.name != null && applied.name!.isNotEmpty) {
        _nameController.text = applied.name!;
      }
      if (applied.description != null && applied.description!.isNotEmpty) {
        _descriptionController.text = applied.description!;
      }
    });
  }
 
 
 
 
 
 
 
 
 
 
 





























  // ===========================================================================
  // 4. CATEGORÍAS Y SUBCATEGORÍAS (CARGA, GESTIÓN CRUD Y SELECCIÓN)
  // ===========================================================================

  /// Consulta las categorías reales desde PostgreSQL (`GET /api/categorias`)
  /// y muestra feedback visible si la petición falla.
  Future<void> _loadCategories() async {
    try {
      final list = await _productRepository.getCategories();
      if (!mounted) return;

      setState(() {
        _categories = list;
        if (_selectedCategoryId == null ||
            !_categories.any((c) => c.id == _selectedCategoryId)) {
          _selectedCategoryId =
              _categories.isNotEmpty ? _categories.first.id : null;
        }
      });
    } catch (e) {
      if (!mounted) return;
      _showErrorSnackBar(
        'Error al cargar categorías: ${e.toString().replaceAll('Exception: ', '')}',
      );
    }
  }
















/// Abre el gestor CRUD + orden de categorías refrescando siempre desde base de datos.
  Future<void> _openManageCategoriesDialog() async {
    final result = await CategoriesManagerDialog.show(
      context,
      initialCategories: _categories,
      // Se eliminó 'onRefreshCategories' que no existía en CategoriesManagerDialog
      onCreateCategory: (name, order) =>
          _productRepository.createCategory(name: name, order: order),
      onUpdateCategory: (id, name, order) =>
          _productRepository.updateCategory(id, name: name, order: order),
      onReorderCategories: (ordered) =>
          _productRepository.reorderCategories(ordered),
      onDeleteCategory: (id) => _productRepository.deleteCategory(id),
    );








    if (result == null || !mounted) return;

    setState(() {
      _categories = result.categories;
      if (result.createdId != null &&
          _categories.any((c) => c.id == result.createdId)) {
        _selectedCategoryId = result.createdId;
      } else if (_selectedCategoryId == null ||
          !_categories.any((c) => c.id == _selectedCategoryId)) {
        _selectedCategoryId =
            _categories.isNotEmpty ? _categories.first.id : null;
      }
    });
  }



















  /// Consulta `GET /api/subcategorias` e hidrata el catálogo disponible.
  Future<void> _loadSubcategories() async {
    if (_isLoadingSubcategories) return;
    setState(() => _isLoadingSubcategories = true);

    try {
      final list = await _subcategoryRepository.getAll();
      if (!mounted) return;
      setState(() => _availableSubcategories = list);
    } catch (e) {
      if (!mounted) return;
      _showErrorSnackBar(
        'Error al cargar subcategorías: ${e.toString().replaceAll('Exception: ', '')}',
      );
    } finally {
      if (mounted) setState(() => _isLoadingSubcategories = false);
    }
  }

  /// Alterna la asignación de una subcategoría por su identificador único.
  void _toggleSubcategory(int subId) {
    setState(() {
      if (_selectedSubcategoryIds.contains(subId)) {
        _selectedSubcategoryIds.remove(subId);
      } else {
        _selectedSubcategoryIds.add(subId);
      }
    });
  }

  /// Abre el modal `+ Gestionar`, persiste en `POST /api/subcategorias` y
  /// selecciona automáticamente la nueva subcategoría en el producto actual.
  Future<void> _openCreateSubcategoryDialog() async {
    final created = await SubcategoryFormDialog.show(
      context,
      onSubmit: ({
        required String name,
        required SubcategoryIconType iconType,
        String? iconName,
        String? imageUrl,
      }) {
        return _subcategoryRepository.create(
          name: name,
          iconType: iconType,
          iconName: iconName,
          imageUrl: imageUrl,
        );
      },
    );

    if (created == null || !mounted) return;

    setState(() {
      _availableSubcategories = [..._availableSubcategories, created];
      if (!_selectedSubcategoryIds.contains(created.id)) {
        _selectedSubcategoryIds.add(created.id);
      }
    });
  }

  // ===========================================================================
  // 5. CÁLCULO FINANCIERO Y VARIANTES (SKUs CON HISTORIAL)
  // ===========================================================================

  /// Calcula el porcentaje de margen bruto sobre costo sin mutar el árbol UI.
  double _computeMarginPercentage() {
    final sale = double.tryParse(_salePriceController.text) ?? 0.0;
    final cost = double.tryParse(_costPriceController.text) ?? 0.0;
    return (cost > 0 && sale > cost) ? ((sale - cost) / cost) * 100 : 0.0;
  }

  /// Actualiza reactivamente el indicador de margen al editar precios.
  void _calculateMargin() {
    final nextMargin = _computeMarginPercentage();
    if (nextMargin == _marginPercentage) return;
    setState(() => _marginPercentage = nextMargin);
  }

  /// Carga en segundo plano el historial de variantes del tenant para autocompletado.
  Future<void> _loadVariantHistory() async {
    try {
      final history = await _productRepository.getVariantHistory();
      if (!mounted) return;
      setState(() => _variantHistory = history);
    } catch (_) {
      // Falla silenciosa controlada: el usuario puede seguir creando variantes manualmente.
    }
  }

  /// Abre el modal de creación de variante conectado al historial del comercio.
  Future<void> _openAddVariantDialog() async {
    final created = await VariantFormDialog.show(
      context,
      productId: widget.productToEdit?.id ?? 0,
      defaultSalePrice: double.tryParse(_salePriceController.text) ?? 0.0,
      defaultCostPrice: double.tryParse(_costPriceController.text),
      variantHistory: _variantHistory,
      existingVariants: _variants,
    );

    if (created == null || !mounted) return;

    setState(() {
      _variants = [..._variants, created];
      _mergeIntoVariantHistory(created);
    });
  }

  /// Abre el modal de edición precargado con la variante seleccionada en [index].
  Future<void> _openEditVariantDialog(int index) async {
    if (index < 0 || index >= _variants.length) return;

    final updated = await VariantFormDialog.show(
      context,
      initialVariant: _variants[index],
      productId: widget.productToEdit?.id ?? 0,
      defaultSalePrice: double.tryParse(_salePriceController.text) ?? 0.0,
      defaultCostPrice: double.tryParse(_costPriceController.text),
      variantHistory: _variantHistory,
      existingVariants: _variants,
      editingIndex: index,
    );

    if (updated == null || !mounted) return;

    setState(() {
      final next = [..._variants];
      next[index] = updated;
      _variants = next;
      _mergeIntoVariantHistory(updated);
    });
  }

  /// Incorpora inmediatamente la variante recién creada o editada al historial en memoria.
  void _mergeIntoVariantHistory(ProductVariant variant) {
    final key =
        '${variant.type.trim().toLowerCase()}::${variant.name.trim().toLowerCase()}';
    final exists = _variantHistory.any(
      (h) =>
          '${h.type.trim().toLowerCase()}::${h.name.trim().toLowerCase()}' ==
          key,
    );
    if (!exists) {
      _variantHistory = [..._variantHistory, variant]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
  }

  // ===========================================================================
  // 6. GALERÍA MULTIMEDIA (CÁMARA MULTIPLATAFORMA, ARCHIVOS Y PORTADA)
  // ===========================================================================

  /// Captura foto usando cámara nativa en Mobile o diálogo WebRTC (webcam/móvil) en Web.
  Future<void> _pickFromCamera() async {
    try {
      final XFile? picked;
      if (kIsWeb) {
        picked = await CameraCaptureDialog.show(context);
      } else {
        picked = await _imagePicker.pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
          maxWidth: 1600,
        );
      }
      if (picked == null || !mounted) return;
      await _processPickedFile(picked);
    } catch (e) {
      if (!mounted) return;
      _showErrorSnackBar('No se pudo abrir la cámara: $e');
    }
  }

  /// Selecciona una imagen desde galería o explorador de archivos del dispositivo.
  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) return;
      await _processPickedFile(picked);
    } catch (e) {
      if (!mounted) return;
      _showErrorSnackBar('No se pudo seleccionar la imagen: $e');
    }
  }

  // Valida tamaño/formato e intercepta con ImageCropperDialog para permitir cortar y girar
  Future<void> _processPickedFile(XFile picked) async {
    final originalBytes = await picked.readAsBytes();
    const maxBytes = 5 * 1024 * 1024;
    if (originalBytes.lengthInBytes > maxBytes) {
      _showErrorSnackBar('La imagen supera el límite máximo de 5 MB.');
      return;
    }

    if (!mounted) return;

    // Abre la herramienta de recorte y rotación (si el usuario cancela, conserva los bytes originales)
    final adjustedBytes = await ImageCropperDialog.show(
      context,
      imageBytes: originalBytes,
      filename: picked.name,
    ) ?? originalBytes;

    final detected = _detectImageFormat(
      bytes: adjustedBytes,
      fallbackMime: picked.mimeType,
      fallbackName: picked.name,
    );
    if (detected == null) {
      _showErrorSnackBar(
        'Formato no soportado. Selecciona una imagen JPG, PNG o WEBP.',
      );
      return;
    }

    final dataUri = 'data:${detected.mime};base64,${base64Encode(adjustedBytes)}';
    final safeName = picked.name.trim().isNotEmpty
        ? picked.name.trim()
        : 'producto_${DateTime.now().millisecondsSinceEpoch}.${detected.ext}';

    if (!mounted) return;
    setState(() {
      _galleryEntries.add(
        _PendingImageEntry.local(
          dataUri: dataUri,
          bytes: adjustedBytes,
          filename: safeName,
          mimeType: detected.mime,
        ),
      );
    });
  }

  /// Promueve la imagen en [index] al índice `0` para fijarla como portada de vitrina.
  void _setFeaturedImage(int index) {
    if (index <= 0 || index >= _galleryEntries.length) return;
    setState(() {
      final selected = _galleryEntries.removeAt(index);
      _galleryEntries.insert(0, selected);
    });
  }

  /// Detecta el formato real (`JPEG`, `PNG` o `WEBP`) mediante magic bytes con fallback a MIME/extensión.
  ({String mime, String ext})? _detectImageFormat({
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
  // 7. VALIDACIÓN, SUBIDA A R2 Y PERSISTENCIA (POST / PUT)
  // ===========================================================================

  /// Sube en paralelo cada imagen local nueva a `/api/productos/upload-imagen`,
  /// conserva el orden de las URLs existentes y despacha `POST` o `PUT`.

// Modificación Quirúrgica: Protección de navegación post-creación y post-edición para evitar pantalla en blanco.

  Future<void> _submitProduct() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final uploadFutures = _galleryEntries.asMap().entries.map((entry) async {
        final i = entry.key;
        final img = entry.value;
        if (!img.isLocal) {
          return img.previewSource;
        }
        final uploadedUrl = await _productRepository.uploadProductImage(
          bytes: img.localBytes!,
          filename: img.filename!,
          mimeType: img.mimeType!,
        );
        // Reemplaza la entrada local en memoria para evitar resubirla si falla el PUT posterior.
        _galleryEntries[i] = _PendingImageEntry.remote(uploadedUrl);
        return uploadedUrl;
      }).toList();

      final resolvedUrls = await Future.wait(uploadFutures);

      final existing = widget.productToEdit;
      final productPayload = _buildProductPayload(existing, resolvedUrls);









// apps/admin-portal/lib/screens/product_form/product_form_handler.dart
// Modificación Quirúrgica: Si es alta (nuevo producto), limpia el formulario y permite cargar otro sin salir de la vista.

      if (existing != null) {
        // Modo Edición: Guarda y regresa al listado anterior
        await _productRepository.updateProduct(
          productId: existing.id,
          product: productPayload,
        );
        if (!mounted) return;
        if (Navigator.canPop(context)) {
          Navigator.of(context).pop(true);
        } else {
          Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
        }
      } else {
        // <!> Modo Alta (Nuevo Producto): Persiste, notifica éxito y limpia el formulario para un nuevo registro
        await _productRepository.createProduct(product: productPayload);
        
        if (!mounted) return;

        // 1. Resetea validadores y campos de texto del formulario
        _formKey.currentState?.reset();
        _nameController.clear();
        _barcodeController.clear();
        _descriptionController.clear();
        _salePriceController.clear();
        _costPriceController.clear();
        _stockController.text = '1';
        _minStockController.text = '5';

        // 2. Limpia galería, variantes temporales y subcategorías seleccionadas
        setState(() {
          _galleryEntries.clear();
          _variants.clear();
          _selectedSubcategoryIds.clear();
          _isSubmitting = false;
        });

        // 3. Muestra feedback visual de éxito sin abandonar la vista
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('¡Producto creado con éxito! Puedes cargar otro.'),
            backgroundColor: Theme.of(context).colorScheme.primary,
            duration: const Duration(seconds: 3),
          ),
        );
      }





      // if (existing != null) {
      //   await _productRepository.updateProduct(
      //     productId: existing.id,
      //     product: productPayload,
      //   );
      // } else {
      //   await _productRepository.createProduct(product: productPayload);
      // }

      // if (!mounted) return;
      
      // // <!> NAVEGACIÓN SEGURA POST-CREACIÓN/EDICIÓN:
      // // Verificamos si la pantalla puede hacer pop; de lo contrario, navegamos de forma segura.
      // if (Navigator.canPop(context)) {
      //   Navigator.of(context).pop(true);
      // } else {
      //   // Fallback defensivo si el stack de rutas quedó huérfano
      //   Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
      // }







    } catch (e) {
      if (!mounted) return;
      _showErrorSnackBar(
        'Error al guardar: ${e.toString().replaceAll('Exception: ', '')}',
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }



  /// Resuelve las entidades [Subcategory] correspondientes a [_selectedSubcategoryIds].
  List<Subcategory> _resolveSelectedSubcategories() {
    return _selectedSubcategoryIds
        .map(
          (subId) => _availableSubcategories.firstWhere(
            (s) => s.id == subId,
            orElse: () => Subcategory(id: subId, name: ''),
          ),
        )
        .toList();
  }

  /// Ensambla la entidad [Product] inmutable incluyendo las URLs ordenadas para `"imagenes"`.
  Product _buildProductPayload(Product? existing, List<String> imageUrls) {
    final trimmedDescription = _descriptionController.text.trim();
    final trimmedBarcode = _barcodeController.text.trim();

    final images = imageUrls
        .asMap()
        .entries
        .map(
          (e) => ProductImage(
            id: 0,
            url: e.value,
            isFeatured: e.key == 0,
          ),
        )
        .toList();

    return Product(
      id: existing?.id ?? 0,
      name: _nameController.text.trim(),
      description: trimmedDescription.isEmpty ? null : trimmedDescription,
      barcode: trimmedBarcode.isEmpty ? null : trimmedBarcode,
      salePrice: double.tryParse(_salePriceController.text) ?? 0.0,
      costPrice: double.tryParse(_costPriceController.text),
      stock: int.tryParse(_stockController.text) ?? 0,
      minStock: int.tryParse(_minStockController.text) ?? 5,
      onlyVariants: _onlyVariants,
      isActive: existing?.isActive ?? true,
      isAvailable: _isAvailable,
      isVisibleInShowcase: _isVisible,
      allowBackorder: _allowBackorder,
      categoryId: _selectedCategoryId ?? existing?.categoryId ?? 1,
      images: images,
      variants: _variants,
      subcategories: _resolveSelectedSubcategories(),
    );
  }

  /// Muestra notificaciones de error usando el token semántico de color del tenant.
  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  // ===========================================================================
  // 8. CONSTRUCCIÓN DE VISTA PRESENTACIONAL
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return ProductFormScreen(
      formKey: _formKey,      // Clave para disparar validaciones de los campos requeridos
      isSubmitting: _isSubmitting, // Estado de envío HTTP: deshabilita el formulario y activa spinner
      isEditing: widget.productToEdit != null,   // Si productToEdit es null es creación (POST); si no, es edición (PUT)
      nameController: _nameController,       // Controladores de texto de datos principales

      barcodeController: _barcodeController,
      descriptionController: _descriptionController,
      salePriceController: _salePriceController,
      costPriceController: _costPriceController,
      stockController: _stockController,
      minStockController: _minStockController,

      // Taxonomía de Categorías
      selectedCategoryId: _selectedCategoryId,
      categories: _categories,
      onCategoryChanged: (id) => setState(() => _selectedCategoryId = id),
      onManageCategories: _openManageCategoriesDialog,
      
      
      // Taxonomía de Subcategorías (Tags)
      availableSubcategories: _availableSubcategories,
      selectedSubcategoryIds: _selectedSubcategoryIds,
      onSubcategoryToggled: _toggleSubcategory,
      onManageSubcategories: _openCreateSubcategoryDialog,
      subcategoryImageBuilder: (sub) => sub.isImageActive ? sub.imageUrl : null,
      
      
      // Proyección de fotos para renderizar en la galería
      imageUrls: galleryEntries
          .map((e) => e.previewSource)
          .toList(growable: false),
      
      onPickFromCamera: _pickFromCamera,
      onPickFromGallery: () => _pickImage(ImageSource.gallery),
      
      
      // NUEVO: Recibe la URL de la foto elegida en Internet y la suma a la galería
      onWebImageSelected: (String remoteUrl) {
        setState(() {
          // Se envuelve en _PendingImageEntry.remote porque es una URL web
          _galleryEntries.add(_PendingImageEntry.remote(remoteUrl));
        });
      },
      
      // Eliminación y cambio de portada (ÚNICAS llamadas legítimas)
      onRemoveImage: (i) => setState(() => _galleryEntries.removeAt(i)),
      onSetFeatured: _setFeaturedImage,


      // Finanzas e interruptores de vitrina
      marginPercentage: _marginPercentage,
      isVisible: _isVisible,
      isAvailable: _isAvailable,
      onlyVariants: _onlyVariants,
      allowBackorder: _allowBackorder,
      onVisibleChanged: (v) => setState(() => _isVisible = v),
      onAvailableChanged: (v) => setState(() => _isAvailable = v),
      onOnlyVariantsChanged: (v) => setState(() => _onlyVariants = v),
      onAllowBackorderChanged: (v) => setState(() => _allowBackorder = v),
      
       // Variantes (SKUs)
      variants: _variants,
      onAddVariant: _openAddVariantDialog,
      onEditVariant: _openEditVariantDialog,
      onRemoveVariant: (i) => setState(() => _variants.removeAt(i)),
      onSubmit: _submitProduct,
      showAiAssistant: _hasAiAssistant,
      onAiSuggest: _openAiSuggestSheet,

    );
  }
}