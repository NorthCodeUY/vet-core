// apps/admin-portal/lib/screens/product_form/widgets/web_image_search_dialog.dart

// Propósito: Modal interactivo para buscar y seleccionar fotos oficiales de productos
// en Internet estilo Hiopos, con bypass de CORS vía CDN y auto-descarte de imágenes rotas.

// =============================================================================
// IMPORTACIONES
// =============================================================================

import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../../../network/api_client.dart';
import '../../../../network/api_endpoints.dart';

// =============================================================================
// 1. WIDGET PÚBLICO: WebImageSearchDialog (StatefulWidget)
// ==========c===================================================================

/// Modal estilo Hiopos para buscar fotos de productos en Internet sin salir del panel.
///
/// Características arquitectónicas:
/// - **Zero Hardcoding**: Textos genéricos adaptables a cualquier rubro (veterinaria, boutique, etc.).
/// - **Bypass de CORS**: Enruta las fotos externas mediante el CDN seguro de Cloudflare:
///   Documentación oficial de wsrv.nl: https://wsrv.nl/docs/
/// - **Filtro dinámico de fallas**: Si un servidor externo está caído, la imagen rota
///   se oculta automáticamente de la pantalla sin mostrar íconos feos ni errores.
class WebImageSearchDialog extends StatefulWidget {
  /// Nombre inicial para disparar la búsqueda automática (ej: "Tiza para lanares Roja").
  final String initialQuery;

  /// Callback que retorna la URL de la imagen que el usuario eligió con un toque.
  final ValueChanged<String> onImageSelected;

  const WebImageSearchDialog({
    super.key,
    required this.initialQuery,
    required this.onImageSelected,
  });

  /// Método estático que permite abrir este diálogo desde cualquier parte del código
  /// con una sola línea: `WebImageSearchDialog.show(context, initialQuery: ..., ...);`
  /// evitando tener que escribir `showDialog(...)` repetidamente.
  static Future<void> show(
    BuildContext context, {
    required String initialQuery,
    required ValueChanged<String> onImageSelected,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true, // Permite cerrar tocando fuera del modal
      builder: (_) => WebImageSearchDialog(
        initialQuery: initialQuery,
        onImageSelected: onImageSelected,
      ),
    );
  }

  /// Crea el estado mutable que gestiona la búsqueda, la red y la grilla de fotos.
  @override
  State<WebImageSearchDialog> createState() => _WebImageSearchDialogState();
}

// =============================================================================
// 2. ESTADO INTERNO DEL DIÁLOGO (_WebImageSearchDialogState)
// =============================================================================

/// Administra los estados de carga, lista de resultados, errores y selección activa.
class _WebImageSearchDialogState extends State<WebImageSearchDialog> {
  // Controlador para leer y modificar el texto del buscador
  final TextEditingController _queryController = TextEditingController();

  // Cliente HTTP centralizado con interceptores y timeouts
  final ApiClient _apiClient = ApiClient();

  // Lista de URLs encontradas devueltas por el backend FastAPI
  List<String> _imageUrls = [];

  // Conjunto de URLs que fallaron al cargar (error 403, 404 o 500 en el sitio de origen)
  // Las URLs aquí guardadas se excluyen automáticamente de la grilla visual.
  final Set<String> _failedUrls = {};

  bool _isLoading = false;      // true: Muestra spinner mientras busca en DuckDuckGo/Google
  String? _errorMessage;       // Mensaje de error si la petición falla
  String? _selectedUrl;         // URL que el usuario tocó (marcada con borde y tilde azul)

  // ===========================================================================
  // 3. CICLO DE VIDA (initState y dispose)
  // ===========================================================================

  @override
  void initState() {
    super.initState();
    // Prellena el campo de búsqueda con el nombre que el usuario ya escribió en el formulario
    _queryController.text = widget.initialQuery;

    // Si el nombre no está vacío, ejecuta la búsqueda en Internet inmediatamente al abrir
    if (widget.initialQuery.trim().isNotEmpty) {
      _performSearch();
    }
  }

  @override
  void dispose() {
    // Libera el controlador de texto de la memoria al cerrar el diálogo
    _queryController.dispose();
    super.dispose();
  }

  // ===========================================================================
  // 4. LÓGICA DE RED Y RESOLUCIÓN DE CORS
  // ===========================================================================















  /// Convierte una URL externa en una URL optimizada y libre de restricciones CORS.
  ///
  /// En Flutter Web, CanvasKit bloquea imágenes externas por políticas del navegador.
  /// Usamos 'wsrv.nl' (servicio de imágenes open-source sobre red Cloudflare)
  /// que inyecta 'Access-Control-Allow-Origin: *' y convierte la foto a formato WebP liviano.
  
  /// Añadimos '&errorredirect=...' o parámetros de bypass para que wsrv.nl 
  /// devuelva un placeholder o maneje el error en el servidor en lugar de estallar en el cliente.
  /// Doc: https://wsrv.nl/docs/



  String _toCorsProxyUrl(String originalUrl) {
    // Si la imagen ya viene de nuestro servidor local o Cloudflare R2, no necesita proxy


    if (originalUrl.contains('localhost') || originalUrl.contains('r2.cloudflarestorage')) {
      return originalUrl;
    }
    // w=300&h=300: Redimensiona miniatura cuadrada
    // fit=contain: No corta el producto
    // output=webp: Máxima compresión y velocidad de carga
    // il: Entrelazado para carga progresiva
    return 'https://wsrv.nl/?url=${Uri.encodeComponent(originalUrl)}&w=300&h=300&fit=contain&output=webp&il';
  
    //<!> Version anterior 
    // return 'https://wsrv.nl/?url=${Uri.encodeComponent(originalUrl)}&w=300&h=300&fit=contain&output=webp';
  }

  /// Consulta el endpoint FastAPI `GET /api/ia/buscar-imagenes?q=...`
  Future<void> _performSearch() async {
    final query = _queryController.text.trim();
    if (query.isEmpty) return;

    // Reinicia estados visuales antes de la consulta
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _selectedUrl = null;
      _failedUrls.clear(); // Limpia la lista negra de fotos rotas de la búsqueda previa
    });

    try {
      final response = await _apiClient.dio.get(
        ApiEndpoints.searchWebImages(query),
      );

      if (!mounted) return;

      final rawList = response.data;
      if (rawList is List) {
        setState(() {
          // Filtra que sean URLs válidas de tipo HTTP/HTTPS
          _imageUrls = rawList
              .map((e) => e.toString().trim())
              .where((url) => url.startsWith('http'))
              .toList();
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
        _errorMessage = e.response?.data?['detail'] ?? 'No se encontraron imágenes para "$query".';
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error de conexión al buscar imágenes en Internet.';
        _isLoading = false;
      });
    }
  }

  // ===========================================================================
  // 5. CONSTRUCCIÓN DE INTERFAZ (Dividida en trozos legibles)
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Filtro reactivo en memoria: solo muestra las URLs que NO hayan fallado
    final validUrls = _imageUrls.where((url) => !_failedUrls.contains(url)).toList();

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
              // TROZO 1: Encabezado del diálogo con título y botón de cerrar (X)
              _buildHeader(context, colorScheme, theme),
              const SizedBox(height: 16),

              // TROZO 2: Barra de búsqueda con input de texto y botón 'Buscar'
              _buildSearchBar(),
              const SizedBox(height: 16),

              // TROZO 3: Cuerpo principal (Spinner, Mensaje de Error o Grilla de Fotos)
              Expanded(
                child: _buildBody(colorScheme, validUrls),
              ),
              const SizedBox(height: 16),

              // TROZO 4: Botonera inferior ('Cancelar' y 'Usar esta Foto')
              _buildBottomActions(),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 6. SUBWIDGETS ATÓMICOS
  // ===========================================================================

  /// Trozo 1: Cabecera con ícono institucional, títulos y botón cerrar
  Widget _buildHeader(BuildContext context, ColorScheme colorScheme, ThemeData theme) {
    return Row(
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
                'Selecciona una foto oficial del producto o marca',
                style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close, size: 20),
          tooltip: 'Cerrar',
        ),
      ],
    );
  }

  /// Trozo 2: Barra de búsqueda reactiva
  Widget _buildSearchBar() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _queryController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _performSearch(),
            decoration: InputDecoration(
              hintText: 'Ej: Tiza para lanares Roja, Alimento perros 15kg...',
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
    );
  }

  /// Trozo 3: Cuerpo dinámico según estado (Cargando / Error / Grilla)
  Widget _buildBody(ColorScheme colorScheme, List<String> validUrls) {
    // Estado A: Consultando al backend
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Buscando imágenes oficiales en alta resolución...'),
          ],
        ),
      );
    }

    // Estado B: Ocurrió un error en la búsqueda
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: TextStyle(color: colorScheme.error),
          ),
        ),
      );
    }

    // Estado C: No hay resultados válidos disponibles
    if (validUrls.isEmpty) {
      return Center(
        child: Text(
          _failedUrls.isNotEmpty && _imageUrls.isNotEmpty
              ? 'Las fotos encontradas no pudieron cargarse por restricciones externas.'
              : 'Escribe el nombre o marca del producto y presiona "Buscar".',
          style: TextStyle(color: colorScheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
      );
    }

    // Estado D: Grilla de fotos encontradas
    return GridView.builder(
      physics: const BouncingScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,        // 3 columnas de fotos
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.0,    // Miniaturas cuadradas
      ),
      itemCount: validUrls.length,
      itemBuilder: (context, index) {
        final originalUrl = validUrls[index];
        final proxyUrl = _toCorsProxyUrl(originalUrl); // URL procesada sin CORS
        final isSelected = _selectedUrl == originalUrl;

        return GestureDetector(
          onTap: () {
            setState(() => _selectedUrl = originalUrl);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              color: Colors.white,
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
                    proxyUrl,
                    fit: BoxFit.contain, // Muestra el producto entero sin recortarlo
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return Center(
                        child: CircularProgressIndicator(
                          value: progress.expectedTotalBytes != null
                              ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
                              : null,
                          strokeWidth: 2,
                        ),
                      );
                    },
                    // Si el servidor de origen falla (error 500, etc.), la foto se oculta de la grilla
                    errorBuilder: (_, __, ___) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && !_failedUrls.contains(originalUrl)) {
                          setState(() {
                            _failedUrls.add(originalUrl);
                          });
                        }
                      });
                      return const SizedBox.shrink();
                    },
                  ),
                  // Tilde azul sobre la foto seleccionada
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
    );
  }

  /// Trozo 4: Botonera inferior de confirmación
  Widget _buildBottomActions() {
    return Row(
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
                  // Devuelve la URL original limpia al formulario
                  widget.onImageSelected(_selectedUrl!);
                  Navigator.of(context).pop();
                },
          icon: const Icon(Icons.check_circle_outline, size: 18),
          label: const Text('Usar esta Foto'),
        ),
      ],
    );
  }
}