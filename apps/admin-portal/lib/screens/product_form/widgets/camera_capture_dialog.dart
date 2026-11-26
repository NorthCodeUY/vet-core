// apps/admin-portal/lib/screens/product_form/widgets/camera_capture_dialog.dart
// Propósito: Diálogo de captura fotográfica en vivo para Web (webcam de notebook y
// cámara de navegador móvil) sin acoplar lógica de negocio al formulario.

import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

/// Diálogo modal de captura fotográfica en vivo mediante `camera` (`camera_web`).
///
/// Permite previsualizar la cámara (trasera, frontal o webcam), alternar entre
/// dispositivos disponibles, capturar una imagen y confirmar o repetir la toma
/// antes de retornar el [XFile] al controlador padre (`ProductFormHandler`).
class CameraCaptureDialog extends StatefulWidget {
  /// Crea el diálogo modal de captura fotográfica.
  const CameraCaptureDialog({super.key});

  /// Abre el diálogo de cámara y retorna el [XFile] capturado o `null` si se cancela.
  static Future<XFile?> show(BuildContext context) {
    return showDialog<XFile>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const CameraCaptureDialog(),
    );
  }

  @override
  State<CameraCaptureDialog> createState() => _CameraCaptureDialogState();
}

class _CameraCaptureDialogState extends State<CameraCaptureDialog> {
  List<CameraDescription> _cameras = const [];
  int _selectedCameraIndex = 0;
  CameraController? _controller;

  bool _isInitializing = true;
  bool _isCapturing = false;
  String? _errorMessage;

  XFile? _capturedFile;
  Uint8List? _capturedBytes;

  @override
  void initState() {
    super.initState();
    _initCameras();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  /// Descubre cámaras disponibles priorizando cámara trasera en móviles cuando exista.
  Future<void> _initCameras() async {
    try {
      final cameras = await availableCameras();
      if (!mounted) return;

      if (cameras.isEmpty) {
        setState(() {
          _isInitializing = false;
          _errorMessage =
              'No se detectó ninguna cámara disponible en este dispositivo.';
        });
        return;
      }

      // En celulares con múltiples lentes, prioriza la cámara trasera para fotografiar productos.
      final backIndex = cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      _cameras = cameras;
      _selectedCameraIndex = backIndex != -1 ? backIndex : 0;

      await _startController(_cameras[_selectedCameraIndex]);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage =
            'No se pudo acceder a la cámara. Verifica los permisos del navegador o que el sitio corra bajo HTTPS/localhost.';
      });
    }
  }

  /// Inicializa el controlador de video sobre la cámara seleccionada liberando la anterior.
  Future<void> _startController(CameraDescription description) async {
    setState(() {
      _isInitializing = true;
      _errorMessage = null;
    });

    final previous = _controller;
    _controller = null;
    await previous?.dispose();

    final nextController = CameraController(
      description,
      ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await nextController.initialize();
      if (!mounted) {
        await nextController.dispose();
        return;
      }
      setState(() {
        _controller = nextController;
        _isInitializing = false;
      });
    } catch (e) {
      await nextController.dispose();
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage =
            'Permiso denegado o cámara ocupada por otra aplicación.';
      });
    }
  }

  /// Alterna entre las cámaras detectadas (frontal/trasera o webcams conectadas).
  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isInitializing || _isCapturing) return;
    _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
    await _startController(_cameras[_selectedCameraIndex]);
  }

  /// Captura el frame actual y carga sus bytes en memoria para previsualización multiplataforma.
  Future<void> _takePhoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isCapturing) {
      return;
    }

    setState(() => _isCapturing = true);
    try {
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      if (!mounted) return;

      setState(() {
        _capturedFile = file;
        _capturedBytes = bytes;
        _isCapturing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isCapturing = false;
        _errorMessage = 'Error al capturar la fotografía: $e';
      });
    }
  }

  /// Descarta la captura actual para volver a la vista previa en vivo.
  void _retakePhoto() {
    setState(() {
      _capturedFile = null;
      _capturedBytes = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(theme, colorScheme),
            Flexible(
              child: Container(
                width: double.infinity,
                color: colorScheme.surfaceContainerLowest,
                child: _buildViewport(theme, colorScheme),
              ),
            ),
            _buildFooterActions(colorScheme),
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
          Icon(Icons.photo_camera_outlined, color: colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Capturar Foto de Producto',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (_cameras.length > 1 && _capturedBytes == null)
            IconButton(
              tooltip: 'Cambiar cámara',
              onPressed: _switchCamera,
              icon: const Icon(Icons.cameraswitch_outlined),
            ),
          IconButton(
            tooltip: 'Cerrar',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget _buildViewport(ThemeData theme, ColorScheme colorScheme) {
    if (_isInitializing) {
      return const SizedBox(
        height: 320,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null) {
      return SizedBox(
        height: 280,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.videocam_off_outlined,
                size: 44,
                color: colorScheme.error,
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_capturedBytes != null) {
      return AspectRatio(
        aspectRatio: 4 / 3,
        child: Image.memory(_capturedBytes!, fit: BoxFit.contain),
      );
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox(height: 320);
    }

    return AspectRatio(
      aspectRatio: controller.value.aspectRatio > 0
          ? controller.value.aspectRatio
          : 4 / 3,
      child: CameraPreview(controller),
    );
  }

  Widget _buildFooterActions(ColorScheme colorScheme) {
    if (_errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cerrar'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _initCameras,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    if (_capturedFile != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton.icon(
              onPressed: _retakePhoto,
              icon: const Icon(Icons.replay),
              label: const Text('Repetir'),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(_capturedFile),
              icon: const Icon(Icons.check),
              label: const Text('Usar foto'),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FilledButton.icon(
            onPressed: _isInitializing || _isCapturing ? null : _takePhoto,
            icon: _isCapturing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colorScheme.onPrimary,
                    ),
                  )
                : const Icon(Icons.camera_alt),
            label: Text(_isCapturing ? 'Capturando...' : 'Tomar Foto'),
          ),
        ],
      ),
    );
  }
}