// apps/admin-portal/lib/network/api_endpoints.dart

/// Catálogo centralizado de rutas y endpoints de la API REST (FastAPI).
///
/// Arquitectura defensiva:
/// 1. `abstract final class`: Impide instanciaciones accidentales o herencias indebidas (Dart 3).
/// 2. Cero Hardcoding: Centraliza los paths de red para evitar strings mágicos en repositorios.
/// 3. Métodos dinámicos: Construye URLs parametrizadas de forma tipada (`/recurso/$id`).
abstract final class ApiEndpoints {
  // Constructor privado para garantizar que la clase funcione exclusivamente como namespace estático.
  ApiEndpoints._();

  // ===========================================================================
  // 1. MÓDULO DE AUTENTICACIÓN, PERFIL Y OPERADORES (OAuth2 / JWT)
  // ===========================================================================

  /// Emisión de tokens de acceso OAuth2 (`POST`).
  /// Espera formato `x-www-form-urlencoded` con claves `username` y `password`.
  static const String login = '/api/auth/token';

  /// Validación o renovación anticipada del Bearer Token activo (`POST`).
  static const String refresh = '/api/auth/refresh';
  static const String refreshToken = '/api/auth/refresh';

  /// Revocación voluntaria de sesión y marcado de desconexión (`POST`).
  static const String logout = '/api/auth/logout';

  /// Consulta del perfil completo del operador actualmente autenticado (`GET`).
  /// Devuelve ID, email, nombre completo, alias y rol de sistema.
  static const String authMe = '/api/auth/me';




 
  /// Consulta imágenes web para autocompletar catálogo sin descargar archivos localmente.
  /// GET /api/ia/buscar-imagenes?q=Bravecto+20kg
  static String searchWebImages(String query) => 
      '/api/ia/buscar-imagenes?q=${Uri.encodeComponent(query)}';




  /// Actualización de credenciales propias del operador (`PATCH`).
  /// Requiere contraseña actual para confirmar cambios de email, nombre o nueva clave.
  static const String authMeCredentials = '/api/auth/me/credenciales';

  /// Listado de cuentas administrativas del tenant (`GET`) — Exclusivo rol ADMIN.
  static const String authUsers = '/api/auth/usuarios';

  /// Modificación de credenciales de un operador subordinado por ID (`PATCH`) — Exclusivo ADMIN.
  static String authUserCredentials(int userId) => '/api/auth/usuarios/$userId/credenciales';

  // ===========================================================================
  // 2. MÓDULO DE PRODUCTOS, INVENTARIO Y VITRINA
  // ===========================================================================

  /// Ruta base para creación de productos (`POST`) y consulta pública (`GET`).
  static const String products = '/api/productos';
  static const String productos = '/api/productos';

  /// Endpoint maestro que retorna todos los productos con variantes y stock para el panel (`GET`).
  static const String adminProducts = '/api/productos/admin_todos';

  /// Listado paginado/filtrado de administración (`GET`).
  static const String adminProductsList = '/api/productos/admin/listado';

  /// Búsqueda administrativa con filtros avanzados por query `search` y categoría `cat_id` (`GET`).
  static const String adminFilteredProducts = '/api/productos/admin/filtrados';

  /// Operaciones puntuales sobre un producto por ID (`GET`, `PUT`, `DELETE`).
  /// - `PUT`: Actualización integral de atributos, códigos y precios.
  /// - `DELETE`: Baja lógica del catálogo (`prod_activo = false`).
  static String productById(int id) => '/api/productos/$id';

  /// Conmutador booleano para publicar o pausar un producto en la vitrina online (`PATCH`).
  static String toggleShowcase(int id) => '/api/productos/$id/vitrina';

  /// Endpoint comodín para actualizar banderas de activación general de producto (`PATCH`).
  static const String toggleProductActive = '/api/productos';

  // ===========================================================================
  // 3. IDENTIFICACIÓN FÍSICA Y GENERACIÓN DE CÓDIGOS QR
  // ===========================================================================

  /// Retorna los datos codificados o URI de enlace rápido para el producto [id] (`GET`).
  /// Útil para generar etiquetas de góndola o escaneo de inventario físico. <!>
  static String productQr(int id) => '/api/productos/$id/qr';

  /// Descarga el renderizado gráfico directo en PNG/SVG del código QR del producto [id] (`GET`). <!>
  static String productQrImage(int id) => '/api/productos/$id/qr/imagen';

  // ===========================================================================
  // 4. MULTIMEDIA Y ALMACENAMIENTO CLOUD (Cloudflare R2)
  // ===========================================================================

  /// Subida directa de imágenes al bucket Cloudflare R2 (`POST` multipart/form-data).
  /// Procesa la imagen, genera versión webp optimizada y devuelve la URL pública.
  static const String uploadProductImageR2 = '/api/productos/upload-imagen';

  /// Vincula una imagen ya alojada o archivo binario a un producto existente [id] (`POST`).
  /// Permite marcar el flag [principal] para establecerla como portada de catálogo.
  static String uploadProductImage(int id, {bool principal = false}) =>
      '/api/productos/$id/imagenes?principal=$principal';

  // ===========================================================================
  // 5. TAXONOMÍA: CATEGORÍAS Y SUBCATEGORÍAS
  // ===========================================================================

  /// Consulta de árbol de categorías (`GET`) o creación de nueva categoría (`POST`).
  static const String categorias = '/api/categorias';

  /// Operaciones sobre una categoría específica por ID (`GET`, `PUT`, `DELETE`).
  static String categoriaById(int id) => '/api/categorias/$id';

  /// Persistencia masiva del nuevo orden secuencial visual de las categorías (`POST` / `PUT`).
  static const String categoriasReordenar = '/api/categorias/reordenar';

  /// Listado general de etiquetas secundarias/subcategorías (`GET`) o alta (`POST`).
  static const String subcategorias = '/api/subcategorias';

  /// Operaciones individuales sobre una subcategoría por ID (`GET`, `PUT`, `DELETE`).
  static String subcategoriaDetalle(int id) => '/api/subcategorias/$id';

  // ===========================================================================
  // 6. ASISTENCIA DE INTELIGENCIA ARTIFICIAL (IA)
  // ===========================================================================

  /// Endpoint de IA para autocompletar fichas técnicas, títulos atractivos y descripciones (`POST`).
  /// Analiza el borrador del producto y devuelve sugerencias optimizadas para SEO y venta.
  static const String aiSuggestProduct = '/api/ia/sugerir-producto';

  // ===========================================================================
  // 7. MÓDULO DE PEDIDOS Y CONFIGURACIÓN COMERCIAL (Reserva SaaS)
  // ===========================================================================

  /// Listado y recepción de órdenes de compra emitidas desde el storefront web (`GET`).
  static const String orders = '/api/pedidos';

  /// Consulta detallada y cambio de estado transaccional de un pedido por ID (`GET`, `PATCH`).
  static String orderById(int id) => '/api/pedidos/$id';

  /// Parámetros operacionales del tenant: datos bancarios, WhatsApp, sucursales y horarios (`GET`, `PUT`).
  static const String businessSettings = '/api/configuracion';
}