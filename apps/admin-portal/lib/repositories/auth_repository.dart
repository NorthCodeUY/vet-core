// apps/admin-portal/lib/repositories/auth_repository.dart
// Propósito: Orquestar autenticación OAuth2, persistencia segura de JWT y restauración de sesión.

import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:admin_portal/models/auth_models.dart';
import 'package:admin_portal/network/api_client.dart';
import 'package:admin_portal/network/api_endpoints.dart';

/// Repositorio de autenticación y gestión de sesión JWT para el portal SaaS.
///
/// Centraliza el login OAuth2 contra FastAPI, almacena el token de acceso en
/// almacenamiento cifrado ([FlutterSecureStorage]) y recuerda el último usuario
/// en preferencias locales para agilizar re-autenticaciones tras expiración.
class AuthRepository {
  // ===========================================================================
  // 1. ESTADO Y DEPENDENCIAS PRIVADAS
  // ===========================================================================

  /// Cliente HTTP Dio configurado con interceptores y base URL.
  final ApiClient _apiClient;

  /// Almacén seguro para resguardar el JWT de forma cifrada en el dispositivo.
  final FlutterSecureStorage _storage;

  /// Clave canónica del JWT en almacenamiento cifrado.
  static const String _tokenKey = 'auth_access_token';

  /// Clave no sensible para prellenar el último identificador usado tras logout/expiración.
  static const String _lastUserKey = 'auth_last_username';

  // ===========================================================================
  // 2. CONSTRUCTOR
  // ===========================================================================

  /// Crea una instancia de [AuthRepository] permitiendo inyección de dependencias para tests.
  AuthRepository({
    ApiClient? apiClient,
    FlutterSecureStorage? storage,
  })  : _apiClient = apiClient ?? ApiClient(),
        _storage = storage ?? const FlutterSecureStorage();

  // ===========================================================================
  // 3. ACCIONES PÚBLICAS DE AUTENTICACIÓN Y SESIÓN
  // ===========================================================================

  /// Autentica al usuario contra FastAPI (`POST /api/auth/token`).
  ///
  /// Recibe [credentials] en formato OAuth2 (`x-www-form-urlencoded`), persiste
  /// el JWT resultante en almacenamiento cifrado y guarda el nombre de usuario.
  Future<AuthSession> login(LoginCredentials credentials) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.login,
        data: {
          'username': credentials.username,
          'password': credentials.password,
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          // Evita que AuthInterceptor adjunte un token previo o expirado en el endpoint de login.
          extra: {'requiresAuth': false},
        ),
      );

      final session = AuthSession.fromJson(response.data as Map<String, dynamic>);

      // Persistencia segura del token y recuerdo de usuario
      await _storage.write(key: _tokenKey, value: session.accessToken);
      await _saveLastUsername(credentials.username);

      return session;
    } on DioException catch (e) {
      final message = e.response?.data?['detail'] ?? 'Error de conexión con el servidor.';
      throw Exception(message);
    }
  }

  /// Consulta los datos del operador actualmente logueado (`GET /api/auth/me`). <!>
  ///
  /// Devuelve el modelo inmutable [UserProfileModel] con email, nombre y rol.
  Future<UserProfileModel> getProfile() async {
    try {
      // Usamos _apiClient privado correctamente
      final response = await _apiClient.dio.get(ApiEndpoints.authMe);
      
      // Parseamos la respuesta de FastAPI a nuestro modelo fuertemente tipado
      return UserProfileModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final message = _extractErrorMessage(e, fallback: 'No se pudo obtener el perfil de usuario.');
      throw Exception(message);
    }
  }

  /// Actualiza credenciales y renueva el token JWT (`PATCH /api/auth/me/credenciales`). <!>
  ///
  /// Al recibir respuesta exitosa (200 OK), sobrescribe inmediatamente el token
  /// en [_storage] para mantener la sesión viva sin desloguear al operador.
  Future<AuthSession> updateCredentials(UpdateCredentialsRequest request) async {
    try {
      final response = await _apiClient.dio.patch(
        ApiEndpoints.authMeCredentials,
        data: request.toJson(),
      );

      // Usamos el modelo real de tu proyecto: AuthSession
      final session = AuthSession.fromJson(response.data as Map<String, dynamic>);

      // ⚠️ Persistencia inmediata del nuevo Bearer Token generado por FastAPI
      await _storage.write(key: _tokenKey, value: session.accessToken);

      // Si actualizó el email/usuario, actualizamos también la preferencia local
      if (request.nuevoEmail != null && request.nuevoEmail!.isNotEmpty) {
        await _saveLastUsername(request.nuevoEmail!);
      }

      return session;
    } on DioException catch (e) {
      final message = _extractErrorMessage(e, fallback: 'Error al actualizar credenciales.');
      throw Exception(message);
    }
  }

  /// Verifica si existe un JWT almacenado y vigente para habilitar Auto-Login.
  Future<bool> hasActiveSession() async {
    try {
      final token = await _storage.read(key: _tokenKey);
      if (token == null || token.isEmpty) return false;

      if (_isJwtExpired(token)) {
        await _storage.delete(key: _tokenKey);
        return false;
      }

      return true;
    } catch (_) {
      await logout();
      return false;
    }
  }

  /// Recupera el JWT activo almacenado o `null` si no hay sesión iniciada.
  Future<String?> getActiveToken() async {
    try {
      return await _storage.read(key: _tokenKey);
    } catch (_) {
      return null;
    }
  }

  /// Obtiene el último usuario que inició sesión exitosamente para prellenar el formulario.
  Future<String?> getLastUsername() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastUserKey);
  }

  /// Revoca la sesión local eliminando el JWT del almacenamiento cifrado.
  Future<void> logout() async {
    await _storage.delete(key: _tokenKey);
  }

  // ===========================================================================
  // 4. HELPERS PRIVADOS DE PROCESAMIENTO
  // ===========================================================================

  /// Persiste el username en SharedPreferences no sensible.
  Future<void> _saveLastUsername(String username) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastUserKey, username);
  }

  /// Extrae el mensaje de error de FastAPI (`detail`), mapeando códigos HTTP comunes. <!>
  String _extractErrorMessage(DioException e, {required String fallback}) {
    if (e.response?.data is Map) {
      final data = e.response!.data as Map;
      if (data.containsKey('detail')) {
        final detail = data['detail'];
        // Si el backend envía un string simple: "Contraseña incorrecta"
        if (detail is String) return detail;
        // Si el backend envía un error de validación Pydantic: [{"msg": "..."}]
        if (detail is List && detail.isNotEmpty) {
          return detail.first['msg']?.toString() ?? fallback;
        }
      }
    }
    // Fallbacks semánticos por código de estado HTTP
    if (e.response?.statusCode == 401) return 'Contraseña actual incorrecta.';
    if (e.response?.statusCode == 409) return 'El nuevo email o usuario ya pertenece a otra cuenta.';
    if (e.response?.statusCode == 403) return 'No tiene permisos para modificar esta cuenta.';
    if (e.response?.statusCode == 400) return 'Datos inválidos o incompletos.';
    return fallback;
  }

  /// Decodifica el payload del JWT sin dependencias externas para evaluar expiración local.
  bool _isJwtExpired(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return false;

      final normalized = base64Url.normalize(parts[1]);
      final payloadJson = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(payloadJson) as Map<String, dynamic>;

      final exp = payload['exp'];
      if (exp is! num) return false;

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final expMs = (exp * 1000).toInt();
      return nowMs >= (expMs - 30000);
    } catch (_) {
      return true;
    }
  }
}