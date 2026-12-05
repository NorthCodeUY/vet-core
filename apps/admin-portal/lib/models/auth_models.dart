// apps/admin-portal/lib/models/auth_models.dart

/// Credenciales necesarias para autenticarse en FastAPI mediante OAuth2 Password Flow.
class LoginCredentials {
  final String username;
  final String password;

  const LoginCredentials({
    required this.username,
    required this.password,
  });

  Map<String, dynamic> toJson() => {
    'username': username,
    'password': password,
  };
}


// lib/models/auth_models.dart

///  Modelo inmutable que representa la información del perfil del operador actual
class UserProfileModel {
  final int id;
  final String email;
  final String nombre;
  final String nombreMostrar;
  final String rol;
  final bool activo;

  const UserProfileModel({
    required this.id,
    required this.email,
    required this.nombre,
    required this.nombreMostrar,
    required this.rol,
    required this.activo,
  });

  factory UserProfileModel.fromJson(Map<String, dynamic> json) {
    return UserProfileModel(
      id: json['usu_id'] as int? ?? 0,
      email: json['usu_email'] as String? ?? '',
      nombre: json['usu_nombre'] as String? ?? '',
      nombreMostrar: json['usu_nombre_mostrar'] as String? ?? '',
      rol: json['usu_rol'] as String? ?? 'OPERADOR',
      activo: json['usu_activo'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
    'usu_id': id,
    'usu_email': email,
    'usu_nombre': nombre,
    'usu_nombre_mostrar': nombreMostrar,
    'usu_rol': rol,
    'usu_activo': activo,
  };
}

///  DTO para despacho del payload JSON a PATCH /api/auth/me/credenciales
class UpdateCredentialsRequest {
  final String passwordActual;
  final String? nuevoEmail;
  final String? nuevoNombre;
  final String? nuevoNombreMostrar;
  final String? nuevaPassword;

  const UpdateCredentialsRequest({
    required this.passwordActual,
    this.nuevoEmail,
    this.nuevoNombre,
    this.nuevoNombreMostrar,
    this.nuevaPassword,
  });

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {
      'password_actual': passwordActual.trim(),
    };

    if (nuevoEmail != null && nuevoEmail!.trim().isNotEmpty) {
      data['nuevo_email'] = nuevoEmail!.trim();
    }
    if (nuevoNombre != null && nuevoNombre!.trim().isNotEmpty) {
      data['nuevo_nombre'] = nuevoNombre!.trim();
    }
    if (nuevoNombreMostrar != null && nuevoNombreMostrar!.trim().isNotEmpty) {
      data['nuevo_nombre_mostrar'] = nuevoNombreMostrar!.trim();
    }
    if (nuevaPassword != null && nuevaPassword!.isNotEmpty) {
      data['nueva_password'] = nuevaPassword!;
    }

    return data;
  }
}

























/// Representación de la sesión autenticada con JWT.
class AuthSession {
  final String accessToken;
  final String tokenType;

  const AuthSession({
    required this.accessToken,
    required this.tokenType,
  });

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      accessToken: json['access_token'] as String,
      tokenType: json['token_type'] as String? ?? 'bearer',
    );
  }
}