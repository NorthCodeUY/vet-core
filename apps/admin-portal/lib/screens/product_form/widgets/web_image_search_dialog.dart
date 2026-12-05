// apps/admin-portal/lib/screens/product_form/widgets/web_image_search_dialog.dart



// apps/admin-portal/lib/screens/product_form/widgets/web_image_search_dialog.dart

import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../../../network/api_client.dart';
import '../../../../network/api_endpoints.dart';

/// Modal estilo Hiopos para buscar fotos de productos directamente en Internet.
class WebImageSearchDialog extends StatefulWidget {
  /// Nombre preliminar del producto para prellenar la búsqueda (ej: "Bravecto 20 a 40 kg").
  final String initialQuery;

  /// Callback que devuelve la URL pública de la imagen seleccionada por el usuario.
  final ValueChanged<String> onImageSelected;

  const WebImageSearchDialog({
    super.key,
    required this.initialQuery,
    required this.onImageSelected,
  });

  /// Método estático auxiliar para abrir el modal desde cualquier sección.
  static Future<void> show(
    BuildContext context, {
    required String initialQuery,
    required ValueChanged<String> onImageSelected,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => WebImageSearchDialog(
        initialQuery: initialQuery,
        onImageSelected: onImageSelected,
      ),
    );
  }

  @override
  State<WebImageSearchDialog> createState() => _WebImageSearchDialogState();
}

class _WebImageSearchDialogState extends State<WebImageSearchDialog> {
  final TextEditingController _queryController = TextEditingController();
  final ApiClient _apiClient = ApiClient();

  List<String> _imageUrls = [];
  bool _isLoading = false;
  String? _errorMessage;
  String? _selectedUrl;

  @override
  void initState() {
    super.initState();
    _queryController.text = widget.initialQuery;
    // Si viene con nombre, dispara la búsqueda automáticamente
    if (widget.initialQuery.trim().isNotEmpty) {
      _performSearch();
    }
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  /// Realiza la consulta HTTP al backend para obtener URLs de imágenes.
  Future<void> _performSearch() async {
    final query = _queryController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _selectedUrl = null;
    });

    try {
      final response = await _apiClient.dio.get(
        ApiEndpoints.searchWebImages(query),
      );

      if (!mounted) return;

      // El backend devuelve una lista de strings: ["https://...", "https://..."]
      final rawList = response.data;
      if (rawList is List) {
        setState(() {
          _imageUrls = rawList.map((e) => e.toString()).toList();
          _isLoading = false;
        });
      } else {
        setState(() {
          _imageUrls = [];
          _isLoading = false;
        });
      }
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.response?.data?['detail'] ?? 'No se pudieron cargar imágenes para "$query".';
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error inesperado al buscar imágenes en Internet.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: colorScheme.surface,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // --- Cabecera del Diálogo ---
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.travel_explore, color: colorScheme.onSecondaryContainer, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Buscar Foto en Internet',
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Selecciona una foto oficial del medicamento o producto',
                          style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // --- Barra de Búsqueda Integrada ---
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _queryController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _performSearch(),
                      decoration: InputDecoration(
                        hintText: 'Ej: Bravecto perros 20 a 40 kg, Pipeta Frontline...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _queryController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _queryController.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.tonalIcon(
                    onPressed: _isLoading ? null : _performSearch,
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    label: const Text('Buscar'),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // --- Cuerpo: Grilla de Fotos o Estados ---
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 12),
                            Text('Buscando imágenes en alta resolución...'),
                          ],
                        ),
                      )
                    : _errorMessage != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: colorScheme.error),
                              ),
                            ),
                          )
                        : _imageUrls.isEmpty
                            ? Center(
                                child: Text(
                                  'Escribe el nombre del medicamento o marca y presiona "Buscar".',
                                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                                  textAlign: TextAlign.center,
                                ),
                              )
                            : GridView.builder(
                                physics: const BouncingScrollPhysics(),
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3, // 3 columnas de miniaturas
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  childAspectRatio: 1.0, // Cuadradas
                                ),
                                itemCount: _imageUrls.length,
                                itemBuilder: (context, index) {
                                  final url = _imageUrls[index];
                                  final isSelected = _selectedUrl == url;

                                  return GestureDetector(
                                    onTap: () {
                                      setState(() => _selectedUrl = url);
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 180),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: isSelected ? colorScheme.primary : colorScheme.outlineVariant,
                                          width: isSelected ? 3.0 : 1.0,
                                        ),
                                        boxShadow: isSelected
                                            ? [
                                                BoxShadow(
                                                  color: colorScheme.primary.withValues(alpha: 0.25),
                                                  blurRadius: 8,
                                                  spreadRadius: 2,
                                                )
                                              ]
                                            : null,
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(9),
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            Image.network(
                                              url,
                                              fit: BoxFit.contain,
                                              loadingBuilder: (context, child, progress) {
                                                if (progress == null) return child;
                                                return Center(
                                                  child: CircularProgressIndicator(
                                                    value: progress.expectedTotalBytes != null
                                                        ? progress.cumulativeBytesLoaded /
                                                            progress.expectedTotalBytes!
                                                        : null,
                                                    strokeWidth: 2,
                                                  ),
                                                );
                                              },
                                              errorBuilder: (_, __, ___) => Container(
                                                color: colorScheme.surfaceContainerHighest,
                                                child: const Icon(Icons.broken_image_outlined, size: 28),
                                              ),
                                            ),
                                            if (isSelected)
                                              Positioned(
                                                top: 6,
                                                right: 6,
                                                child: CircleAvatar(
                                                  radius: 12,
                                                  backgroundColor: colorScheme.primary,
                                                  child: const Icon(Icons.check, size: 16, color: Colors.white),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
              ),
              const SizedBox(height: 16),

              // --- Botonera Inferior ---
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _selectedUrl == null
                        ? null
                        : () {
                            widget.onImageSelected(_selectedUrl!);
                            Navigator.of(context).pop();
                          },
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('Usar esta Foto'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
