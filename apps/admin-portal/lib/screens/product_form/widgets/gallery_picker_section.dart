// apps/admin-portal/lib/screens/product_form/widgets/gallery_picker_section.dart
// Propósito: Sección visual de galería multimedia con soporte para Pegar (Clipboard),
// Buscador Web, Cámara y Galería local.

import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'form_section_card.dart';
import 'web_image_search_dialog.dart';

import 'package:flutter/services.dart' as services;
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

class GalleryPickerSection extends StatefulWidget {
  final List<String> imageUrls;
  final String productName;
  final VoidCallback? onAddImage;
  final VoidCallback? onPickFromCamera;
  final VoidCallback? onPickFromGallery;
  final ValueChanged<String>? onWebImageSelected;
  final Function(Uint8List bytes, String filename, String mimeType)? onImageBytesAdded;
  final ValueChanged<int> onRemoveImage;
  final ValueChanged<int> onSetFeatured;
  final int maxImages;

  const GalleryPickerSection({
    super.key,
    required this.imageUrls,
    this.productName = '',
    this.onAddImage,
    this.onPickFromCamera,
    this.onPickFromGallery,
    this.onWebImageSelected,
    this.onImageBytesAdded,
    required this.onRemoveImage,
    required this.onSetFeatured,
    this.maxImages = 5,
  });

  @override
  State<GalleryPickerSection> createState() => _GalleryPickerSectionState();
}

class _GalleryPickerSectionState extends State<GalleryPickerSection> {
  // ===========================================================================
  // CICLO DE VIDA Y LISTENER GLOBAL DE DOM PASTE (CTRL + V)
  // ===========================================================================

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _initWebPasteListener();
    }
  }



/// Registra un escuchador nativo en el navegador para capturar eventos 'paste' de imágenes.
  void _initWebPasteListener() {
    html.window.addEventListener('paste', (html.Event event) {
      final clipboardEvent = event as html.ClipboardEvent;
      final items = clipboardEvent.clipboardData?.items;
      if (items == null) return;

      // <!> CORRECCIÓN: Se añade '?? 0' para asegurar que items.length nunca sea null
      for (int i = 0; i < (items.length ?? 0); i++) {
        final dynamic item = items[i];
        if (item != null && item.type.toString().startsWith('image/')) {
          final blob = item.getAsFile();
          if (blob != null) {
            final reader = html.FileReader();
            reader.onLoadEnd.listen((e) {
              final resultString = reader.result as String?;
              if (resultString != null) {
                final commaIndex = resultString.indexOf(',');
                if (commaIndex != -1) {
                  final base64Str = resultString.substring(commaIndex + 1);
                  final bytes = base64Decode(base64Str);
                  
                  if (mounted) {
                    widget.onImageBytesAdded?.call(
                      bytes, 
                      'pasted_image.${item.type.toString().split('/').last}', 
                      item.type.toString(),
                    );
                    _showFeedback(context, '¡Imagen pegada desde el portapapeles!');
                  }
                }
              }
            });
            reader.readAsDataUrl(blob);
            clipboardEvent.preventDefault();
            break;
          }
        }
      }
    });
  }




  // ===========================================================================
  // BOTÓN TÁCTIL "PEGAR"
  // ===========================================================================

  Future<void> _handleButtonPaste() async {
    try {
      if (kIsWeb) {
        final clipboard = html.window.navigator.clipboard;
        if (clipboard != null) {
          try {
            final dynamic items = await clipboard.read();
            if (items != null) {
              for (final item in items) {
                final List<dynamic> types = item.types;
                for (final type in types) {
                  if (type.toString().startsWith('image/')) {
                    final blob = await item.getType(type);
                    final reader = html.FileReader();
                    reader.onLoadEnd.listen((e) {
                      final resultString = reader.result as String?;
                      if (resultString != null) {
                        final commaIndex = resultString.indexOf(',');
                        if (commaIndex != -1) {
                          final base64Str = resultString.substring(commaIndex + 1);
                          final bytes = base64Decode(base64Str);
                          if (mounted) {
                            widget.onImageBytesAdded?.call(bytes, 'pasted_image.png', type.toString());
                            _showFeedback(context, '¡Imagen pegada exitosamente!');
                          }
                        }
                      }
                    });
                    reader.readAsDataUrl(blob);
                    return;
                  }
                }
              }
            }
          } catch (_) {}
        }
      }

      final clipboardData = await services.Clipboard.getData(services.Clipboard.kTextPlain);
      final text = clipboardData?.text?.trim() ?? '';

      if (text.startsWith('http://') || text.startsWith('https://')) {
        widget.onWebImageSelected?.call(text);
        _showFeedback(context, 'Imagen enlazada desde el enlace del portapapeles');
        return;
      }

      _showFeedback(context, 'Presiona Ctrl+V para pegar la imagen copiada.', isError: true);
    } catch (e) {
      _showFeedback(context, 'No se pudo leer el portapapeles.', isError: true);
    }
  }

  void _showFeedback(BuildContext context, String message, {bool isError = false}) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? colorScheme.error : colorScheme.primary,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // ===========================================================================
  // CONSTRUCCIÓN DE INTERFAZ
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final canAddMore = widget.imageUrls.length < widget.maxImages;

    return FormSectionCard(
      icon: Icons.photo_library_outlined,
      title: 'Galería Multimedia',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '${widget.imageUrls.length}/${widget.maxImages} Imágenes',
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSecondaryContainer,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.imageUrls.isNotEmpty)
            _buildFeaturedPreview(colorScheme)
          else
            _buildEmptyDropZone(context, theme, colorScheme),

          const SizedBox(height: 12),

          if (canAddMore) _buildQuickActionButtons(context, colorScheme),

          const SizedBox(height: 12),

          if (widget.imageUrls.isNotEmpty)
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: canAddMore ? widget.imageUrls.length + 1 : widget.imageUrls.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  if (canAddMore && index == widget.imageUrls.length) {
                    return _buildAddTile(context, colorScheme);
                  }
                  return _buildThumbnailTile(colorScheme, index);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildQuickActionButtons(BuildContext context, ColorScheme colorScheme) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _openWebSearch(context),
            icon: const Icon(Icons.travel_explore, size: 15),
            label: const Text('Web', style: TextStyle(fontSize: 11)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: () => _handleButtonPaste(),
            icon: const Icon(Icons.content_paste, size: 15),
            label: const Text('Pegar', style: TextStyle(fontSize: 11)),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: widget.onPickFromCamera ?? widget.onAddImage,
            icon: const Icon(Icons.photo_camera_outlined, size: 15),
            label: const Text('Cámara', style: TextStyle(fontSize: 11)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: widget.onPickFromGallery ?? widget.onAddImage,
            icon: const Icon(Icons.photo_library_outlined, size: 15),
            label: const Text('Galería', style: TextStyle(fontSize: 11)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFeaturedPreview(ColorScheme colorScheme) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: _buildImageContent(widget.imageUrls.first, colorScheme),
          ),
        ),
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

  Widget _buildEmptyDropZone(BuildContext context, ThemeData theme, ColorScheme colorScheme) {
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
            Icon(Icons.add_photo_alternate_outlined, size: 36, color: colorScheme.primary),
            const SizedBox(height: 8),
            Text(
              'Agregar fotos (o haz clic y presiona Ctrl+V)',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Web, Pegar, Cámara o Galería',
              style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThumbnailTile(ColorScheme colorScheme, int index) {
    final isFeatured = index == 0;
    return Stack(
      children: [
        InkWell(
          onTap: isFeatured ? null : () => widget.onSetFeatured(index),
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
                child: _buildImageContent(widget.imageUrls[index], colorScheme),
              ),
            ),
          ),
        ),
        Positioned(
          top: 3,
          right: 3,
          child: InkWell(
            onTap: () => widget.onRemoveImage(index),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: colorScheme.inverseSurface.withValues(alpha: 0.85),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.close, size: 14, color: colorScheme.onInverseSurface),
            ),
          ),
        ),
      ],
    );
  }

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
        child: Icon(Icons.add_photo_alternate_outlined, color: colorScheme.primary),
      ),
    );
  }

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

  Widget _buildBrokenImageFallback(ColorScheme colorScheme) {
    return Container(
      color: colorScheme.surfaceContainerHighest,
      child: Icon(Icons.broken_image_outlined, size: 22, color: colorScheme.outline),
    );
  }

  void _openWebSearch(BuildContext context) {
    WebImageSearchDialog.show(
      context,
      initialQuery: widget.productName,
      onImageSelected: (url) {
        widget.onWebImageSelected?.call(url);
      },
    );
  }

  void _openChoiceSheet(BuildContext context) {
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
                ListTile(
                  leading: Icon(Icons.travel_explore, color: colorScheme.primary),
                  title: const Text('Buscar foto en Internet'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _openWebSearch(context);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.content_paste, color: colorScheme.primary),
                  title: const Text('Pegar imagen del portapapeles'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _handleButtonPaste();
                  },
                ),
                ListTile(
                  leading: Icon(Icons.photo_camera_outlined, color: colorScheme.primary),
                  title: const Text('Tomar foto con cámara'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    (widget.onPickFromCamera ?? widget.onAddImage)?.call();
                  },
                ),
                ListTile(
                  leading: Icon(Icons.photo_library_outlined, color: colorScheme.primary),
                  title: const Text('Elegir de galería o archivos'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    (widget.onPickFromGallery ?? widget.onAddImage)?.call();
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