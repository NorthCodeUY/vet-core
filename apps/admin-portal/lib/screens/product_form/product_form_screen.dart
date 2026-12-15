// apps/admin-portal/lib/screens/product_form/product_form_screen.dart
// Propósito: Vista declarativa pura del formulario maestro de alta y edición integral de productos.

// =============================================================================
// IMPORTACIONES
// =============================================================================

// Biblioteca fundamental de widgets de Flutter.
import 'package:flutter/material.dart';

import 'dart:typed_data'; // Provee 'Uint8List' para validación de bytes en fotos rápidas

// Entidades de dominio del producto (Categoría, Subcategoría, Variantes).
import 'package:admin_portal/models/product/product.dart';

// Secciones modulares atómicas del formulario:
import 'package:admin_portal/screens/product_form/widgets/basic_info_section.dart';
import 'package:admin_portal/screens/product_form/widgets/gallery_picker_section.dart';
import 'package:admin_portal/screens/product_form/widgets/inventory_stock_section.dart';
import 'package:admin_portal/screens/product_form/widgets/pricing_finance_section.dart';
import 'package:admin_portal/screens/product_form/widgets/showcase_switches_section.dart';
import 'package:admin_portal/screens/product_form/widgets/variants_editor_section.dart';

// =============================================================================
// CLASE PRINCIPAL: ProductFormScreen (StatelessWidget)
// =============================================================================

/// Formulario maestro de alta y modificación integral de un producto.
///
/// Sigue el patrón `Screen + Handler`: ensambla las 6 secciones atómicas
/// sin mantener estado mutable ni ejecutar lógica de red directamente.
class ProductFormScreen extends StatelessWidget {
  // ---------------------------------------------------------------------------
  // 1. Controladores de Formulario y Estado de Envío
  // ---------------------------------------------------------------------------

  /// Clave global para validar todos los campos de texto del formulario.
  final GlobalKey<FormState> formKey;

  /// Indica si la petición HTTP está en curso (bloquea la UI y muestra spinner).
  final bool isSubmitting;

  /// true: Edición de producto existente; false: Creación de nuevo producto.
  final bool isEditing;

  // ---------------------------------------------------------------------------
  // 2. Controladores de Texto (Controllers de la Sección Básica)
  // ---------------------------------------------------------------------------

  final TextEditingController nameController;        // Nombre comercial (ej: "Tiza para lanares")
  final TextEditingController barcodeController;     // Código de barras / EAN
  final TextEditingController descriptionController; // Ficha técnica descriptiva
  final TextEditingController salePriceController;   // Precio de venta al público (PVP)
  final TextEditingController costPriceController;   // Costo de compra mayorista
  final TextEditingController stockController;       // Cantidad física actual
  final TextEditingController minStockController;    // Umbral de reposición crítica

  // ---------------------------------------------------------------------------
  // 3. Taxonomía (Categorías y Subcategorías)
  // ---------------------------------------------------------------------------

  final int? selectedCategoryId;                             // ID de la categoría seleccionada
  final List<Category> categories;                           // Lista total de categorías disponibles
  final ValueChanged<int?> onCategoryChanged;                // Callback al elegir una categoría
  final VoidCallback? onManageCategories;                    // Callback para abrir modal de categorías

  final List<Subcategory> availableSubcategories;            // Subcategorías según la categoría activa
  final List<int> selectedSubcategoryIds;                    // IDs de subcategorías marcadas
  final ValueChanged<int> onSubcategoryToggled;              // Callback para marcar/desmarcar tag
  final VoidCallback? onManageSubcategories;                 // Callback para administrar tags
  final String? Function(Subcategory subcategory)? subcategoryImageBuilder;

  // ---------------------------------------------------------------------------
  // 4. Galería Multimedia (Fotos y Búsqueda Web)
  // ---------------------------------------------------------------------------

  /// Lista ordenada de URLs de imágenes del producto.
  final List<String> imageUrls;

  /// Callback genérico de respaldo para agregar foto.
  final VoidCallback? onAddImage;

  /// Callback para tomar foto en vivo con la cámara.
  final VoidCallback? onPickFromCamera;

  /// Callback para seleccionar foto de la galería local.
  final VoidCallback? onPickFromGallery;

  /// Callback que recibe la URL elegida desde el buscador web estilo Hiopos. <!>
  final ValueChanged<String>? onWebImageSelected;

  /// Callback al presionar la cruz para quitar una foto de la lista.
  final ValueChanged<int> onRemoveImage;

  /// Callback al tocar una miniatura para fijarla como foto de portada.
  final ValueChanged<int> onSetFeatured;


    // <!> Error: Undefined class 'Uint8List'. Try changing the name to the name of an existing class, or creating a class with the name 'Uint8List'.
  final Function(Uint8List bytes, String filename, String mimeType)? onImageBytesAdded;

  // ---------------------------------------------------------------------------
  // 5. Precios, Finanzas e Interruptores de Vitrina
  // ---------------------------------------------------------------------------

  final double marginPercentage;             // Margen de ganancia calculado en tiempo real
  final bool isVisible;                      // Visible u oculto en la vitrina web pública
  final bool isAvailable;                    // Habilitado para compra transaccional
  final bool onlyVariants;                   // Si solo se vende bajo combinaciones (talles/pesos)
  final bool allowBackorder;                 // Permitir compra aún sin stock físico
  final ValueChanged<bool> onVisibleChanged;
  final ValueChanged<bool> onAvailableChanged;
  final ValueChanged<bool> onOnlyVariantsChanged;
  final ValueChanged<bool> onAllowBackorderChanged;

  // ---------------------------------------------------------------------------
  // 6. Variantes (SKUs secundarios) y Envío
  // ---------------------------------------------------------------------------

  final List<ProductVariant> variants;       // Lista de variantes de stock/color/medida
  final VoidCallback onAddVariant;           // Callback para abrir diálogo de nueva variante
  final ValueChanged<int>? onEditVariant;    // Callback para modificar variante existente
  final ValueChanged<int> onRemoveVariant;   // Callback para eliminar una variante
  final VoidCallback onSubmit;               // Callback para enviar el formulario completo a FastAPI

  // ---------------------------------------------------------------------------
  // 7. Asistente con Inteligencia Artificial
  // ---------------------------------------------------------------------------

  final bool showAiAssistant;                // Bandera para mostrar el botón de IA
  final VoidCallback? onAiSuggest;           // Callback para autocompletar con IA

  // ===========================================================================
  // CONSTRUCTOR
  // ===========================================================================

  const ProductFormScreen({
    super.key,
    required this.formKey,
    required this.isSubmitting,
    this.isEditing = false,
    required this.nameController,
    required this.barcodeController,
    required this.descriptionController,
    required this.salePriceController,
    required this.costPriceController,
    required this.stockController,
    required this.minStockController,
    required this.selectedCategoryId,
    required this.categories,
    required this.onCategoryChanged,
    this.onManageCategories,
    required this.availableSubcategories,
    required this.selectedSubcategoryIds,
    required this.onSubcategoryToggled,
    this.onManageSubcategories,
    this.subcategoryImageBuilder,
    required this.imageUrls,
    this.onAddImage,
    this.onPickFromCamera,
    this.onPickFromGallery,
    this.onWebImageSelected, // <!> Recibido limpiamente desde el Handler
    required this.onRemoveImage,
    required this.onSetFeatured,
    required this.marginPercentage,
    required this.isVisible,
    required this.isAvailable,
    required this.onlyVariants,
    required this.allowBackorder,
    required this.onVisibleChanged,
    required this.onAvailableChanged,
    required this.onOnlyVariantsChanged,
    required this.onAllowBackorderChanged,
    required this.variants,
    required this.onAddVariant,
    this.onEditVariant,
    required this.onRemoveVariant,
    required this.onSubmit,
    this.showAiAssistant = false,
    this.onAiSuggest,
    this.onImageBytesAdded,

  });

  // ===========================================================================
  // CONSTRUCCIÓN VISUAL
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // --- BARRA SUPERIOR CON ACCIÓN DE GUARDADO ---
      appBar: AppBar(
        title: Text(isEditing ? 'Editar Producto' : 'Nuevo Producto'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: FilledButton.icon(
              onPressed: isSubmitting ? null : onSubmit,
              icon: isSubmitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_circle_outline),
              label: Text(isEditing ? 'Guardar' : 'Publicar'),
            ),
          ),
        ],
        // Barra lineal delgada de carga cuando se está enviando el producto
        bottom: isSubmitting
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(minHeight: 3),
              )
            : null,
      ),

      // --- CUERPO DEL FORMULARIO CON DESPLAZAMIENTO ---
      body: AbsorbPointer(
        absorbing: isSubmitting, // Deshabilita toques mientras se guarda
        child: Form(
          key: formKey,
          child: ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              // SECCIÓN 1: Datos Básicos (Nombre, Código, Categoría)
              BasicInfoSection(
                nameController: nameController,
                barcodeController: barcodeController,
                descriptionController: descriptionController,
                selectedCategoryId: selectedCategoryId,
                categories: categories,
                onCategoryChanged: onCategoryChanged,
                onManageCategories: onManageCategories,
                availableSubcategories: availableSubcategories,
                selectedSubcategoryIds: selectedSubcategoryIds,
                onSubcategoryToggled: onSubcategoryToggled,
                onManageSubcategories: onManageSubcategories,
                subcategoryImageBuilder: subcategoryImageBuilder,
                onScanBarcode: () {},
                showAiAssistant: showAiAssistant,
                onAiSuggest: onAiSuggest,
              ),
              const SizedBox(height: 16),

              // SECCIÓN 2: Galería de Fotos (Web estilo Hiopos, Cámara y Archivos)


              GalleryPickerSection(
                imageUrls: imageUrls,
                productName: nameController.text, // 👈 Pre-llena "Tiza para lanares Verde"
                onAddImage: onAddImage,
                onPickFromCamera: onPickFromCamera,
                onPickFromGallery: onPickFromGallery,
                onWebImageSelected: onWebImageSelected, // 👈 Pasa el callback hacia el Handler
                onRemoveImage: onRemoveImage,
                onSetFeatured: onSetFeatured,
                onImageBytesAdded: onImageBytesAdded,
              ),
              const SizedBox(height: 16),

              // SECCIÓN 3: Precios, Costos y Margen de Utilidad
              PricingFinanceSection(
                salePriceController: salePriceController,
                costPriceController: costPriceController,
                marginPercentage: marginPercentage,
              ),
              const SizedBox(height: 16),

              // SECCIÓN 4: Stock e Inventario
              InventoryStockSection(
                stockController: stockController,
                minStockController: minStockController,
              ),
              const SizedBox(height: 16),

              // SECCIÓN 5: Interruptores de Visibilidad en Vitrina
              ShowcaseSwitchesSection(
                isVisible: isVisible,
                isAvailable: isAvailable,
                onlyVariants: onlyVariants,
                allowBackorder: allowBackorder,
                onVisibleChanged: onVisibleChanged,
                onAvailableChanged: onAvailableChanged,
                onOnlyVariantsChanged: onOnlyVariantsChanged,
                onAllowBackorderChanged: onAllowBackorderChanged,
              ),
              const SizedBox(height: 16),

              // SECCIÓN 6: Editor de Variantes (Talles, Pesos, Colores)
              VariantsEditorSection(
                variants: variants,
                onAddVariant: onAddVariant,
                onEditVariant: onEditVariant,
                onRemoveVariant: onRemoveVariant,
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}