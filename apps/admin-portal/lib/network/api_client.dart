// apps/admin-portal/lib/network/api_client.dart

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:admin_portal/config/app_environment.dart';
import 'interceptors/auth_interceptor.dart';

/// Cliente HTTP centralizado para la comunicación con el silo FastAPI.
///
/// Implementa una envoltura sobre [Dio] que garantiza:
/// 1. Inyección inteligente de `baseUrl` (manejo automático de `/api` y rutas relativas).
/// 2. Configuración uniforme de cabeceras (`Content-Type`, `Accept`).
/// 3. Inyección automática del token JWT mediante [AuthInterceptor].
/// 4. Tiempos de espera (timeouts) estrictos para evitar bloqueos de interfaz.
/// 5. Registro estructurado de logs en modo depuración (Debug Mode).
class ApiClient {
  /// Instancia configurada de Dio para ejecutar peticiones HTTP.
  late final Dio dio;

  /// Constructor que inicializa las opciones globales de red.
  ApiClient() {
    // 1. Resolución y sanitización de la URL base del backend
    String resolvedBaseUrl = AppEnvironment.apiUrl.trim();

    if (kIsWeb) {
      // DETECCIÓN DE ENTORNO EN TIEMPO DE EJECUCIÓN WEB:
      // - Si estamos corriendo el script local (puerto 5050), el servidor de desarrollo 
      //   de Flutter no tiene NGINX, por lo que debemos apuntar directo al puerto 8001 de FastAPI.
      // - Si estamos en producción (Docker), resolvedBaseUrl estará vacío o usará '/api',
      //   permitiendo que tu 'nginx.conf.template' maneje el proxy inverso hacia '${BACKEND_HOST}'.
      if (resolvedBaseUrl.isEmpty || resolvedBaseUrl.startsWith('http://localhost:5050')) {
        resolvedBaseUrl = 'http://localhost:8001/api';
      }
    }

    // <!> 2. GARANTÍA DE TERMINACIÓN EN '/api':
    // Si se especificó una URL absoluta externa (ej: https://api.midominio.com), 
    // nos aseguramos de que termine en '/api' para que coincida con FastAPI.
    if (resolvedBaseUrl.isNotEmpty && !resolvedBaseUrl.endsWith('/api')) {
      resolvedBaseUrl = resolvedBaseUrl.endsWith('/') 
          ? '${resolvedBaseUrl}api' 
          : '$resolvedBaseUrl/api';
    }

    // 3. Inicialización del cliente Dio con la URL y timeouts de producción
    dio = Dio(
      BaseOptions(
        baseUrl: resolvedBaseUrl, // Ej: 'http://localhost:8001/api' o 'https://api.dominio.com/api'
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 15),
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // 4. Registro de interceptores de seguridad y diagnóstico
    _setupInterceptors();
  }

  /// Registra los interceptores de seguridad y diagnóstico.
  void _setupInterceptors() {
    // Interceptor de seguridad: Inyecta Bearer Token y captura errores 401
    dio.interceptors.add(AuthInterceptor());

    // Interceptor de logging: Activo exclusivamente en entorno de desarrollo local
    if (kDebugMode) {
      dio.interceptors.add(
        LogInterceptor(
          request: true,
          requestHeader: true,
          requestBody: true,
          responseHeader: false,
          responseBody: true,
          error: true,
          logPrint: (object) => debugPrint('🌐 [DIO] $object'),
        ),
      );
    }
  }

  // ===========================================================================
  // MÉTODOS DE CONVENIENCIA HTTP (CRUD BÁSICO)
  // ===========================================================================

  /// Petición HTTP GET.
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await dio.get<T>(
      path,
      queryParameters: queryParameters,
      options: options,
    );
  }

  /// Petición HTTP POST.
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await dio.post<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  /// Petición HTTP PUT.
  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await dio.put<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  /// Petición HTTP PATCH.
  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await dio.patch<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  /// Petición HTTP DELETE.
  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await dio.delete<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }
}