// apps/admin-portal/lib/screens/product_form/widgets/gallery_picker_section.dart


// Propósito: Sección visual de galería multimedia para gestionar portada, miniaturas
// y carga de imágenes mediante 3 vías: Web estilo Hiopos, Cámara y Galería local.

// =============================================================================
// IMPORTACIONES
// =============================================================================

// Permite decodificar imágenes locales en Base64 (data:image/png;base64,...).
import 'dart:convert';

// Biblioteca visual central de Flutter Material Design 3.
import 'package:flutter/material.dart';

// Tarjeta contenedora reutilizable con cabecera y bordes redondeados.
import 'form_section_card.dart';

// Modal de búsqueda de fotos en Internet estilo Hiopos.
import 'web_image_search_dialog.dart';





// =============================================================================
// CLASE PRINCIPAL: GalleryPickerSection
// =============================================================================

/// Sección de presentación pura para la galería de fotos del producto.
///
/// Sigue el patrón `Screen + Handler`: delega todas las intenciones hacia
/// `ProductFormHandler` (Cámara, Galería, Búsqueda Web, eliminar y portada).
class GalleryPickerSection extends StatelessWidget {
  // ===========================================================================
  // 1. ESTADO Y CALLBACKS PROVISTOS POR EL HANDLER
  // ===========================================================================

  /// Lista ordenada de URLs (`https://...` o Base64 `data:image/...`).
  /// El índice 0 (`imageUrls.first`) siempre es la portada de vitrina.
  final List<String> imageUrls;

  /// Nombre del producto para prellenar el buscador web estilo Hiopos.
  final String productName;

  /// Callback genérico de respaldo para agregar imagen desde el handler. <!>
  final VoidCallback? onAddImage;





  /// Callback disparado al capturar foto con la cámara del dispositivo.
  final VoidCallback? onPickFromCamera;

  /// Callback disparado al seleccionar foto desde la galería o explorador.
  final VoidCallback? onPickFromGallery;

  /// Callback disparado cuando el usuario elige una imagen desde el buscador web.
  final ValueChanged<String>? onWebImageSelected;

  /// Callback disparado al presionar la cruz (×) sobre una foto para borrarla.
  final ValueChanged<int> onRemoveImage;

  /// Callback disparado al tocar una miniatura secundaria para volverla portada (índice 0).
  final ValueChanged<int> onSetFeatured;

  /// Cantidad máxima de imágenes permitidas por producto (por defecto 5).
  final int maxImages;

  // ===========================================================================
  // 2. CONSTRUCTOR
  // ===========================================================================

  const GalleryPickerSection({
    super.key,
    required this.imageUrls,
    this.productName = '',
    this.onAddImage, // <!> Reincorporado para resolver el error en product_form_screen.dart
    this.onPickFromCamera,
    this.onPickFromGallery,
    this.onWebImageSelected,
    required this.onRemoveImage,
    required this.onSetFeatured,
    this.maxImages = 5,
  });

  // ===========================================================================
  // 3. CONSTRUCCIÓN DE INTERFAZ
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Evaluamos si el comercio aún tiene cupo para agregar más fotos
    final canAddMore = imageUrls.length < maxImages;

    return FormSectionCard(
      icon: Icons.photo_library_outlined,
      title: 'Galería Multimedia',
      // Indicador numérico en la esquina superior derecha (ej: "2/5 Imágenes")
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '${imageUrls.length}/$maxImages Imágenes',
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSecondaryContainer,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ESTADO A: Si ya hay fotos cargadas, muestra la portada grande (16:9).
          if (imageUrls.isNotEmpty)
            _buildFeaturedPreview(colorScheme)
          // ESTADO B: Si no hay fotos, muestra la zona inicial táctil.
          else
            _buildEmptyDropZone(context, theme, colorScheme),

          const SizedBox(height: 12),

          // <!> BOTONERA DE ACCESO RÁPIDO: Las 3 opciones visibles directamente
          if (canAddMore) _buildQuickActionButtons(context, colorScheme),

          const SizedBox(height: 12),

          // TIRA HORIZONTAL DE MINIATURAS: Muestra las fotos cargadas y un botón '+' al final
          if (imageUrls.isNotEmpty)
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: canAddMore ? imageUrls.length + 1 : imageUrls.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  // Si estamos en la última posición y hay cupo, mostramos el botón '+'
                  if (canAddMore && index == imageUrls.length) {
                    return _buildAddTile(context, colorScheme);
                  }
                  // En cualquier otra posición, renderizamos la miniatura con su cruz
                  return _buildThumbnailTile(colorScheme, index);
                },
              ),
            ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 4. SUBWIDGETS: BOTONERA DE ACCESO RÁPIDO
  // ===========================================================================

  /// Construye los 3 botones horizontales:
  /// [ 🌐 En Web ]  [ 📷 Cámara ]  [ 📁 Galería ]
  Widget _buildQuickActionButtons(BuildContext context, ColorScheme colorScheme) {
    return Row(
      children: [
        // OPCIÓN 1: Buscador en Internet estilo Hiopos
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _openWebSearch(context),
            icon: const Icon(Icons.travel_explore, size: 16),
            label: const Text('En Web', style: TextStyle(fontSize: 12)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            ),
          ),
        ),
        const SizedBox(width: 6),

        // OPCIÓN 2: Tomar foto con la cámara (Celular o Webcam)
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onPickFromCamera ?? onAddImage,
            icon: const Icon(Icons.photo_camera_outlined, size: 16),
            label: const Text('Cámara', style: TextStyle(fontSize: 12)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            ),
          ),
        ),
        const SizedBox(width: 6),

        // OPCIÓN 3: Seleccionar archivo desde la memoria del equipo
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onPickFromGallery ?? onAddImage,
            icon: const Icon(Icons.photo_library_outlined, size: 16),
            label: const Text('Galería', style: TextStyle(fontSize: 12)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 5. SUBWIDGETS: PORTADA Y ZONA VACÍA
  // ===========================================================================

  /// Construye la vista previa panorámica (16:9) de la primera imagen de la lista.
  Widget _buildFeaturedPreview(ColorScheme colorScheme) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: _buildImageContent(imageUrls.first, colorScheme),
          ),
        ),
        // Etiqueta flotante dorada/primaria "Portada Vitrina"
        Positioned(
          top: 8,
          left: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: colorScheme.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.star, size: 14, color: colorScheme.onPrimary),
                const SizedBox(width: 4),
                Text(
                  'Portada Vitrina',
                  style: TextStyle(
                    color: colorScheme.onPrimary,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Zona rectangular táctil que se muestra cuando no hay fotos cargadas.
  Widget _buildEmptyDropZone(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    return InkWell(
      onTap: () => _openChoiceSheet(context),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 130,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_photo_alternate_outlined,
              size: 36,
              color: colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Text(
              'Agregar fotos del producto',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Buscar en Internet, usar cámara o subir archivo',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 6. MINIATURAS HORIZONTALES (Thumbnail Tiles)
  // ===========================================================================

  /// Tarjeta de miniatura individual con botón de borrado (×) y toque para fijar portada.
  Widget _buildThumbnailTile(ColorScheme colorScheme, int index) {
    final isFeatured = index == 0;

    return Stack(
      children: [
        InkWell(
          onTap: isFeatured ? null : () => onSetFeatured(index),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: isFeatured
                  ? Border.all(color: colorScheme.primary, width: 2.5)
                  : Border.all(color: colorScheme.outlineVariant),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 74,
                height: 74,
                child: _buildImageContent(imageUrls[index], colorScheme),
              ),
            ),
          ),
        ),
        Positioned(
          top: 3,
          right: 3,
          child: InkWell(
            onTap: () => onRemoveImage(index),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: colorScheme.inverseSurface.withValues(alpha: 0.85),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.close,
                size: 14,
                color: colorScheme.onInverseSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Botón cuadrado '+' al final de la tira para sumar otra imagen.
  Widget _buildAddTile(BuildContext context, ColorScheme colorScheme) {
    return InkWell(
      onTap: () => _openChoiceSheet(context),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 74,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Icon(
          Icons.add_photo_alternate_outlined,
          color: colorScheme.primary,
        ),
      ),
    );
  }

  // ===========================================================================
  // 7. DECODIFICADOR SEGURO DE IMÁGENES (Red vs Base64 Local)
  // ===========================================================================

  /// Determina si la imagen es una URL remota (`http...`) o un String Base64 local.
  Widget _buildImageContent(String source, ColorScheme colorScheme) {
    if (source.startsWith('data:image/')) {
      final commaIndex = source.indexOf(',');
      if (commaIndex != -1) {
        try {
          final bytes = base64Decode(source.substring(commaIndex + 1));
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildBrokenImageFallback(colorScheme),
          );
        } catch (_) {
          return _buildBrokenImageFallback(colorScheme);
        }
      }
    }

    return Image.network(
      source,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _buildBrokenImageFallback(colorScheme),
    );
  }

  /// Ícono de respaldo cuando una imagen no puede cargarse.
  Widget _buildBrokenImageFallback(ColorScheme colorScheme) {
    return Container(
      color: colorScheme.surfaceContainerHighest,
      child: Icon(
        Icons.broken_image_outlined,
        size: 22,
        color: colorScheme.outline,
      ),
    );
  }

  // ===========================================================================
  // 8. DIÁLOGOS Y MODALES DE ELECCIÓN
  // ===========================================================================

  /// Abre directamente el buscador de imágenes en Internet estilo Hiopos.
  void _openWebSearch(BuildContext context) {
    WebImageSearchDialog.show(
      context,
      initialQuery: productName,
      onImageSelected: (url) {
        onWebImageSelected?.call(url);
      },
    );
  }

  /// Despliega el menú inferior con las 3 opciones.
  void _openChoiceSheet(BuildContext context) {
    // Si solo hay un callback genérico (onAddImage), se dispara directamente
    if (onPickFromCamera == null && onPickFromGallery == null && onWebImageSelected == null) {
      onAddImage?.call();
      return;
    }

    final colorScheme = Theme.of(context).colorScheme;

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. Opción Web estilo Hiopos
                ListTile(
                  leading: Icon(Icons.travel_explore, color: colorScheme.primary),
                  title: const Text('Buscar foto en Internet'),
                  subtitle: const Text('Encontrar fotos oficiales del medicamento o marca'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _openWebSearch(context);
                  },
                ),
                // 2. Opción Cámara
                ListTile(
                  leading: Icon(Icons.photo_camera_outlined, color: colorScheme.primary),
                  title: const Text('Tomar foto con cámara'),
                  subtitle: const Text('Usar la cámara del celular o webcam'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    (onPickFromCamera ?? onAddImage)?.call();
                  },
                ),
                // 3. Opción Galería
                ListTile(
                  leading: Icon(Icons.photo_library_outlined, color: colorScheme.primary),
                  title: const Text('Elegir de galería o archivos'),
                  subtitle: const Text('Seleccionar imagen guardada en tu dispositivo'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    (onPickFromGallery ?? onAddImage)?.call();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}