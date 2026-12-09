// apps/admin-portal/lib/network/api_client.dart
// Corrección Quirúrgica: Manejo absoluto para producción NGINX (`/api`) y desarrollo local (`http://localhost:8001/api`).

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:admin_portal/config/app_environment.dart';
import 'interceptors/auth_interceptor.dart';

class ApiClient {
  late final Dio dio;

  ApiClient() {
    String resolvedBaseUrl = AppEnvironment.apiUrl.trim();

    if (kIsWeb) {
      // <!> CORRECCIÓN CRÍTICA DE PRODUCCIÓN:
      // Si estamos en producción (Docker con NGINX), AppEnvironment.apiUrl suele venir vacío
      // o apuntando a localhost. Para que NGINX capture las peticiones mediante el bloque
      // 'location /api/', la baseUrl de Dio DEBE ser exactamente '/api'.
      if (resolvedBaseUrl.isEmpty || 
          resolvedBaseUrl.startsWith('http://localhost') || 
          resolvedBaseUrl.startsWith('https://localhost')) {
        
        // Verificamos si estamos en desarrollo local exacto (ej: flutter run en puerto 5050)
        // Usamos Uri.base.port para saber si el navegador está en el entorno de desarrollo de Flutter.
        final currentPort = Uri.base.port;
        if (currentPort == 5050 || currentPort == 3000) {
          resolvedBaseUrl = 'http://localhost:8001/api';
        } else {
          // En producción (ej: administracion.veterinaria-beltramelli.com), usamos ruta relativa '/api'.
          // De esta forma NGINX hace el proxy pass limpio hacia http://${BACKEND_HOST}/api/.
          resolvedBaseUrl = '/api';
        }
      }
    }

    // Si se especificó una URL externa absoluta, garantizamos que termine en '/api'
    if (resolvedBaseUrl.isNotEmpty && 
        resolvedBaseUrl != '/api' && 
        !resolvedBaseUrl.endsWith('/api')) {
      resolvedBaseUrl = resolvedBaseUrl.endsWith('/') 
          ? '${resolvedBaseUrl}api' 
          : '$resolvedBaseUrl/api';
    }

    dio = Dio(
      BaseOptions(
        baseUrl: resolvedBaseUrl, // Resultado en producción: '/api' -> NGINX lo redirige a FastAPI
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 15),
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    _setupInterceptors();
  }

  void _setupInterceptors() {
    dio.interceptors.add(AuthInterceptor());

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

  Future<Response<T>> get<T>(String path, {Map<String, dynamic>? queryParameters, Options? options}) async =>
      await dio.get<T>(path, queryParameters: queryParameters, options: options);

  Future<Response<T>> post<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options}) async =>
      await dio.post<T>(path, data: data, queryParameters: queryParameters, options: options);

  Future<Response<T>> put<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options}) async =>
      await dio.put<T>(path, data: data, queryParameters: queryParameters, options: options);

  Future<Response<T>> patch<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options}) async =>
      await dio.patch<T>(path, data: data, queryParameters: queryParameters, options: options);

  Future<Response<T>> delete<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options}) async =>
      await dio.delete<T>(path, data: data, queryParameters: queryParameters, options: options);
}