// apps/admin-portal/lib/screens/product_form/widgets/image_cropper_dialog.dart
// Propósito: Modal interactivo con marco de recorte ajustable y rotación 90°
// protegido contra divisiones NaN en Flutter Web y Mobile.

import 'dart:typed_data';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img_lib;

/// Diálogo modal con marco ajustable (crop-box con esquinas interactivas) y rotación 90°.
///
/// Protegido con [LayoutBuilder] y comprobación de preparación ([_isReadyToCrop])
/// para evitar el error `NaN ~/ 3` en Flutter Web.
class ImageCropperDialog extends StatefulWidget {
  final Uint8List imageBytes;
  final String? filename;

  const ImageCropperDialog({
    super.key,
    required this.imageBytes,
    this.filename,
  });

  /// Abre el editor y retorna los bytes recortados y rotados (o `null` si cancela).
  static Future<Uint8List?> show(
    BuildContext context, {
    required Uint8List imageBytes,
    String? filename,
  }) {
    return showDialog<Uint8List>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ImageCropperDialog(
        imageBytes: imageBytes,
        filename: filename,
      ),
    );
  }

  @override
  State<ImageCropperDialog> createState() => _ImageCropperDialogState();
}

class _ImageCropperDialogState extends State<ImageCropperDialog> {
  final _cropController = CropController();

  late Uint8List _currentBytes;
  int _revision = 0; // Fuerza recreación limpia del widget tras cada giro
  bool _isProcessing = false;
  bool _isReadyToCrop = false;
  double? _aspectRatio = 1.0; // 1:1 cuadrado por defecto para catálogo

  @override
  void initState() {
    super.initState();
    _currentBytes = widget.imageBytes;
  }

  /// Gira la imagen 90° a la derecha en memoria usando Dart puro (image).
  void _rotateClockwise() {
    if (_isProcessing) return;

    setState(() {
      _isProcessing = true;
      _isReadyToCrop = false;
    });

    try {
      final decoded = img_lib.decodeImage(_currentBytes);
      if (decoded == null) {
        setState(() => _isProcessing = false);
        return;
      }

      final rotated = img_lib.copyRotate(decoded, angle: 90);
      final encodedBytes = Uint8List.fromList(img_lib.encodeJpg(rotated, quality: 92));

      setState(() {
        _currentBytes = encodedBytes;
        _revision++; // Clave nueva para que Crop reinicie el cálculo sin arrastrar NaN
        _isProcessing = false;
      });
    } catch (_) {
      setState(() => _isProcessing = false);
    }
  }

  /// Dispara el recorte validando que el widget ya esté inicializado en pantalla.
  void _applyCrop() {
    if (_isProcessing) return;

    // Si aún no terminó de calcular el canvas o falló el frame, devuelve los bytes actuales seguros
    if (!_isReadyToCrop) {
      Navigator.of(context).pop(_currentBytes);
      return;
    }

    setState(() => _isProcessing = true);
    _cropController.crop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
        child: Column(
          children: [
            _buildHeader(theme, colorScheme),
            if (_isProcessing)
              const LinearProgressIndicator(minHeight: 3)
            else
              const Divider(height: 1),
            // LayoutBuilder garantiza dimensiones finitas antes de dibujar el canvas de recorte
            Expanded(
              child: Container(
                color: Colors.black87,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    return SizedBox(
                      width: constraints.maxWidth,
                      height: constraints.maxHeight,
                      child: Crop(
                        key: ValueKey('crop_rev_${_revision}_${_currentBytes.lengthInBytes}'),
                        image: _currentBytes,
                        controller: _cropController,
                        aspectRatio: _aspectRatio,
                        baseColor: Colors.black,
                        maskColor: Colors.black54,
                        progressIndicator: const CircularProgressIndicator(),
                        interactive: true,
                        fixCropRect: false,
                        // Configuración del marco visual de recorte
                        cornerDotBuilder: (size, edgeAlignment) => const DotControl(
                          color: Colors.white,
                          padding: 4,
                        ),
                        // Valida que la imagen ya se calculó en el viewport (evita NaN ~/ 3)
                        onStatusChanged: (status) {
                          if (status == CropStatus.ready && mounted) {
                            setState(() => _isReadyToCrop = true);
                          } else if (status == CropStatus.cropping && mounted) {
                            setState(() => _isProcessing = true);
                          }
                        },
                        
                        onCropped: (result) {
                          if (result is CropSuccess) {
                            final bytes = result.croppedImage;
                            if (bytes.isNotEmpty) {
                              Navigator.of(context).pop(bytes);
                              return;
                            }
                          }
                          // Fallback seguro: si falla el recorte, devuelve la imagen con su rotación actual
                          Navigator.of(context).pop(_currentBytes);
                        },
                        
                      ),
                    );
                  },
                ),
              ),
            ),
            const Divider(height: 1),
            _buildToolbar(theme, colorScheme),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme, ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Icon(Icons.crop_rotate, color: colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recortar y Girar Fotografía',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Ajusta las esquinas del marco o gira la foto',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Cancelar',
            onPressed: _isProcessing ? null : () => Navigator.of(context).pop(null),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar(ThemeData theme, ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Selector de proporción de marco
              Wrap(
                spacing: 6,
                children: [
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: const Text('1:1'),
                    selected: _aspectRatio == 1.0,
                    onSelected: _isProcessing
                        ? null
                        : (_) => setState(() {
                              _aspectRatio = 1.0;
                              _cropController.aspectRatio = 1.0;
                            }),
                  ),
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: const Text('4:3'),
                    selected: _aspectRatio == 4 / 3,
                    onSelected: _isProcessing
                        ? null
                        : (_) => setState(() {
                              _aspectRatio = 4 / 3;
                              _cropController.aspectRatio = 4 / 3;
                            }),
                  ),
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: const Text('Libre'),
                    selected: _aspectRatio == null,
                    onSelected: _isProcessing
                        ? null
                        : (_) => setState(() {
                              _aspectRatio = null;
                              _cropController.aspectRatio = null;
                            }),
                  ),
                ],
              ),
              // Botón de giro 90°
              OutlinedButton.icon(
                onPressed: _isProcessing ? null : _rotateClockwise,
                icon: const Icon(Icons.rotate_right, size: 20),
                label: const Text('Girar 90°'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _isProcessing ? null : () => Navigator.of(context).pop(_currentBytes),
                child: const Text('Usar sin recortar'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _isProcessing ? null : _applyCrop,
                icon: const Icon(Icons.check),
                label: const Text('Listo / Aplicar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}