// apps/admin-portal/lib/widgets/dashboard_top_bar.dart


// =============================================================================
// IMPORTACIONES
// =============================================================================

// Biblioteca fundamental de Flutter para renderizado y Material Design 3.
import 'package:flutter/material.dart';

// Modelos tipados para el perfil y el despacho de credenciales.
import '../models/auth_models.dart';

// Repositorio que ejecuta las peticiones HTTP hacia FastAPI.
import '../repositories/auth_repository.dart';






import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../repositories/auth_repository.dart';
import '../services/pwa/pwa_service.dart';
import 'account_security_dialog.dart';




/// Acciones disponibles en el menú contextual superior.
enum _MenuAction {
  settings,
  security,
  refreshApp,
  logout,
}








/// Barra de navegación superior administrativa.
class DashboardTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String subtitle;
  final String userName;
  final String userRole;
  final String? userAvatarUrl;
  final AuthRepository authRepository;
  final VoidCallback onSettingsPressed;
  final VoidCallback onLogoutPressed;
  final VoidCallback? onProfileUpdated;

  const DashboardTopBar({
    super.key,
    this.title = 'Vitrina & Catálogo',
    this.subtitle = 'Vitrina',
    this.userName = 'Administrador',
    this.userRole = 'Admin Silo',
    this.userAvatarUrl,
    required this.authRepository,
    required this.onSettingsPressed,
    required this.onLogoutPressed,
    this.onProfileUpdated,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AppBar(
      backgroundColor: colorScheme.surfaceContainerLowest,
      elevation: 0,
      scrolledUnderElevation: 1,
      titleSpacing: 16,
      title: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              'assets/tenant/logo.png',
              height: 36,
              width: 36,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Container(
                height: 36,
                width: 36,
                color: colorScheme.secondaryContainer,
                child: Icon(
                  Icons.storefront,
                  size: 20,
                  color: colorScheme.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurface,
                ),
              ),
              Text(
                subtitle,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        PopupMenuButton<_MenuAction>(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.menu, size: 20, color: colorScheme.onSurface),
          ),
          offset: const Offset(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onSelected: (action) {
            switch (action) {
              case _MenuAction.settings:
                onSettingsPressed();
                break;
              case _MenuAction.security:
                AccountSecurityDialog.show(
                  context,
                  authRepository: authRepository,
                  onCredentialsUpdated: onProfileUpdated,
                );
                break;
              case _MenuAction.refreshApp:
                PwaService.applyUpdateAndReload();
                break;
              case _MenuAction.logout:
                onLogoutPressed();
                break;
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem<_MenuAction>(
              enabled: false,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: colorScheme.primaryContainer,
                    backgroundImage: userAvatarUrl != null
                        ? NetworkImage(userAvatarUrl!)
                        : null,
                    child: userAvatarUrl == null
                        ? Icon(
                            Icons.person,
                            color: colorScheme.onPrimaryContainer,
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        userName,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        userRole,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem<_MenuAction>(
              value: _MenuAction.settings,
              child: Row(
                children: [
                  Icon(Icons.settings_outlined, size: 20),
                  SizedBox(width: 12),
                  Text('Configuración'),
                ],
              ),
            ),
            const PopupMenuItem<_MenuAction>(
              value: _MenuAction.security,
              child: Row(
                children: [
                  Icon(Icons.shield_outlined, size: 20),
                  SizedBox(width: 12),
                  Text('Seguridad de la cuenta'),
                ],
              ),
            ),
            if (kIsWeb)
              const PopupMenuItem<_MenuAction>(
                value: _MenuAction.refreshApp,
                child: Row(
                  children: [
                    Icon(Icons.system_update_alt, size: 20),
                    SizedBox(width: 12),
                    Text('Actualizar versión'),
                  ],
                ),
              ),
            const PopupMenuDivider(),
            PopupMenuItem<_MenuAction>(
              value: _MenuAction.logout,
              child: Row(
                children: [
                  Icon(Icons.logout, size: 20, color: colorScheme.error),
                  const SizedBox(width: 12),
                  Text(
                    'Cerrar Sesión',
                    style: TextStyle(
                      color: colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(width: 16),
      ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 4);
}

// =============================================================================
// WIDGET PRINCIPAL DEL DIÁLOGO (StatefulWidget)
// =============================================================================

/// Diálogo modal interactivo para actualizar usuario, nombre y contraseñas.
///
/// Implementa diseño adaptable: en pantallas anchas (Web/Desktop) mantiene
/// un ancho máximo ordenado, y en pantallas estrechas (Móviles) apila los
/// campos verticalmente para evitar desbordamientos visuales.
class AccountSecurityDialog extends StatefulWidget {
  /// Repositorio inyectado para comunicarse con los endpoints de autenticación.
  final AuthRepository authRepository;

  /// Callback opcional para avisarle a la pantalla principal que recargue el perfil.
  final VoidCallback? onCredentialsUpdated;

  const AccountSecurityDialog({
    super.key,
    required this.authRepository,
    this.onCredentialsUpdated,
  });

  /// Método estático para abrir este modal de forma limpia desde cualquier botón.
  static Future<void> show(
    BuildContext context, {
    required AuthRepository authRepository,
    VoidCallback? onCredentialsUpdated,
  }) {
    return showDialog<void>(
      context: context,
      // true: permite tocar fuera del diálogo para cancelarlo cómodamente
      barrierDismissible: true,
      builder: (_) => AccountSecurityDialog(
        authRepository: authRepository,
        onCredentialsUpdated: onCredentialsUpdated,
      ),
    );
  }

  @override
  State<AccountSecurityDialog> createState() => _AccountSecurityDialogState();
}

// =============================================================================
// ESTADO DEL DIÁLOGO
// =============================================================================

class _AccountSecurityDialogState extends State<AccountSecurityDialog> {
  // Llave única global para validar todos los campos de texto del Form al guardar.
  final _formKey = GlobalKey<FormState>();

  // Controladores de texto para leer y escribir el contenido de cada input:
  final _currentPasswordController = TextEditingController();
  final _emailController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  // Banderas de estado interno:
  bool _isLoading = false;          // true: botón bloqueado con spinner de envío
  bool _isFetchingProfile = true;   // true: cargando datos iniciales del operador
  bool _obscureCurrent = true;      // true: oculta la contraseña actual con puntos
  bool _obscureNew = true;          // true: oculta la nueva clave con puntos
  bool _obscureConfirm = true;      // true: oculta la confirmación con puntos

  // ===========================================================================
  // CICLO DE VIDA (initState y dispose)
  // ===========================================================================

  @override
  void initState() {
    super.initState();
    // Apenas el diálogo se monta en pantalla, consultamos FastAPI para precargar datos.
    _loadCurrentProfile();
  }

  @override
  void dispose() {
    // Liberamos de la memoria del dispositivo todos los controladores al cerrar el modal.
    _currentPasswordController.dispose();
    _emailController.dispose();
    _fullNameController.dispose();
    _displayNameController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // ===========================================================================
  // MÉTODOS DE NEGOCIO Y PETICIONES
  // ===========================================================================

  /// Consulta 'GET /api/auth/me' para rellenar los inputs con la información actual.
  Future<void> _loadCurrentProfile() async {
    try {
      // <!> Error: The method 'getProfile' isn't defined for the type 'AuthRepository'.
      // Try correcting the name to the name of an existing method, or defining a method named 'getProfile'.

      final profile = await widget.authRepository.getProfile();

      // Si el usuario cerró el diálogo antes de que la red responda, salimos limpiamente.
      if (!mounted) return;

      setState(() {
        _emailController.text = profile.email;
        _fullNameController.text = profile.nombre;
        _displayNameController.text = profile.nombreMostrar;
        _isFetchingProfile = false; // Datos listos, mostramos el formulario
      });
    } catch (_) {
      if (!mounted) return;
      // Ante fallo de red, quitamos la pantalla de carga para que pueda reintentar
      setState(() => _isFetchingProfile = false);
    }
  }

  /// Valida el formulario y despacha los datos a 'PATCH /api/auth/me/credenciales'.
  Future<void> _handleSubmit() async {
    // 1. Ejecuta todas las validaciones de los TextFormField.
    if (!_formKey.currentState!.validate()) return;

    final newPass = _newPasswordController.text;
    final confirmPass = _confirmPasswordController.text;

    // 2. Si ingresó una nueva contraseña, validamos que ambas sean exactamente iguales.
    if (newPass.isNotEmpty && newPass != confirmPass) {
      _showSnackBar('Las contraseñas nuevas no coinciden.', isError: true);
      return;
    }

    // 3. Activamos animación de carga y deshabilitamos botones para evitar doble clic.
    setState(() => _isLoading = true);

    try {
      // 4. Construimos el DTO con datos sanitizados.
      final request = UpdateCredentialsRequest(
        passwordActual: _currentPasswordController.text,
        nuevoEmail: _emailController.text.trim(),
        nuevoNombre: _fullNameController.text.trim(),
        nuevoNombreMostrar: _displayNameController.text.trim(),
        nuevaPassword: newPass.isNotEmpty ? newPass : null,
      );

      // <!> updateCredentials Error: The method 'updateCredentials' isn't defined for the type 'AuthRepository'.
      // Try correcting the name to the name of an existing method, or defining a method named 'updateCredentials'.

      // 5. Enviamos la petición. Si es 200 OK, AuthRepository guarda el nuevo token.
      await widget.authRepository.updateCredentials(request);

      if (!mounted) return;

      // 6. Cerramos la ventana modal.
      Navigator.of(context).pop();

      // 7. Notificamos al usuario y refrescamos la vista superior si corresponde.
      _showSnackBar('Credenciales actualizadas exitosamente.');
      widget.onCredentialsUpdated?.call();

    } catch (e) {
      if (!mounted) return;
      // Mostramos el error devuelto por FastAPI (ej: 401 Contraseña incorrecta)
      _showSnackBar(e.toString().replaceAll('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Muestra una alerta visual inferior respetando los colores del tema.
  void _showSnackBar(String message, {bool isError = false}) {
    final theme = Theme.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(
            color: isError ? theme.colorScheme.onError : theme.colorScheme.onPrimary,
          ),
        ),
        backgroundColor: isError ? theme.colorScheme.error : theme.colorScheme.primary,
        behavior: SnackBarBehavior.floating, // Flotante para no tapar barras de navegación
      ),
    );
  }

  // ===========================================================================
  // CONSTRUCCIÓN VISUAL DEL DIÁLOGO (Manejo estricto de Posiciones)
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Medidas de pantalla y teclado:
    final screenWidth = MediaQuery.sizeOf(context).width;
    // Detecta si es una pantalla angosta (como un celular) para acomodar los inputs
    final isCompact = screenWidth < 420;

    return Dialog(
      // [POSICIÓN 1]: Margen perimetral de seguridad para que el diálogo nunca
      // toque los bordes del dispositivo ni la barra de estado superior.
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      
      // Esquinas redondeadas según la guía visual Material 3
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: colorScheme.surface,
      surfaceTintColor: colorScheme.surfaceTint,

      // [POSICIÓN 2]: ConstrainedBox limita el ancho para que en Web/PC no se estire demasiado.
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 480, // Ancho ideal de lectura en escritorio
        ),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: _isFetchingProfile
              // Estado 1: Pantalla de carga mientras se consultan los datos del perfil
              ? const SizedBox(
                  height: 180,
                  child: Center(
                    child: CircularProgressIndicator(),
                  ),
                )
              // Estado 2: Formulario activo
              : Form(
                  key: _formKey,
                  // [POSICIÓN 3]: SingleChildScrollView esencial.
                  // Permite desplazarse cuando el teclado táctil se levanta y reduce el alto útil.
                  child: SingleChildScrollView(
                    // Rebote suave al llegar al límite del formulario
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min, // Ocupa solo el alto necesario
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // --- ENCABEZADO: Título, ícono y botón de cerrar ---
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.shield_outlined,
                                color: colorScheme.onPrimaryContainer,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Seguridad de la Cuenta',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.close, size: 20),
                              tooltip: 'Cerrar',
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        Text(
                          'Actualice sus datos de acceso o cambie su contraseña. Ingrese su clave actual para confirmar.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.3,
                          ),
                        ),
                        const Divider(height: 24),

                        // --- CAMPO OBLIGATORIO: Contraseña Actual ---
                        TextFormField(
                          controller: _currentPasswordController,
                          obscureText: _obscureCurrent,
                          decoration: InputDecoration(
                            labelText: 'Contraseña Actual *',
                            hintText: 'Ingrese su clave actual',
                            prefixIcon: const Icon(Icons.key_outlined),
                            suffixIcon: IconButton(
                              icon: Icon(_obscureCurrent ? Icons.visibility_off : Icons.visibility),
                              onPressed: () => setState(() => _obscureCurrent = !_obscureCurrent),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Ingrese su contraseña actual para confirmar.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        // --- CAMPO: Usuario o Email ---
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Usuario / Email de Acceso',
                            hintText: 'admin@comercio.com',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (value) {
                            if (value != null && value.trim().isNotEmpty && value.trim().length < 3) {
                              return 'Mínimo 3 caracteres sin espacios.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        // [POSICIÓN 4]: Layout Adaptable.
                        // Si la pantalla es angosta (<420px), apila los inputs uno debajo del otro.
                        // Si hay suficiente ancho, los coloca en paralelo (Row).
                        if (isCompact) ...[
                          TextFormField(
                            controller: _fullNameController,
                            decoration: const InputDecoration(
                              labelText: 'Nombre Completo',
                              prefixIcon: Icon(Icons.badge_outlined),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _displayNameController,
                            decoration: const InputDecoration(
                              labelText: 'Alias / Mostrar',
                              prefixIcon: Icon(Icons.face_outlined),
                            ),
                          ),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _fullNameController,
                                  decoration: const InputDecoration(
                                    labelText: 'Nombre Completo',
                                    prefixIcon: Icon(Icons.badge_outlined),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _displayNameController,
                                  decoration: const InputDecoration(
                                    labelText: 'Alias / Mostrar',
                                    prefixIcon: Icon(Icons.face_outlined),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 18),

                        // --- SUBTÍTULO: Cambio opcional de clave ---
                        Text(
                          'Cambio de Contraseña (Opcional)',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // --- CAMPO: Nueva Contraseña ---
                        TextFormField(
                          controller: _newPasswordController,
                          obscureText: _obscureNew,
                          decoration: InputDecoration(
                            labelText: 'Nueva Contraseña',
                            hintText: 'Dejar vacío si no desea cambiarla',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(_obscureNew ? Icons.visibility_off : Icons.visibility),
                              onPressed: () => setState(() => _obscureNew = !_obscureNew),
                            ),
                          ),
                          validator: (value) {
                            if (value != null && value.isNotEmpty && value.length < 6) {
                              return 'Mínimo 6 caracteres.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        // --- CAMPO: Confirmar Nueva Contraseña ---
                        TextFormField(
                          controller: _confirmPasswordController,
                          obscureText: _obscureConfirm,
                          decoration: InputDecoration(
                            labelText: 'Confirmar Nueva Contraseña',
                            prefixIcon: const Icon(Icons.lock_reset_outlined),
                            suffixIcon: IconButton(
                              icon: Icon(_obscureConfirm ? Icons.visibility_off : Icons.visibility),
                              onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                            ),
                          ),
                          validator: (value) {
                            if (_newPasswordController.text.isNotEmpty && (value == null || value.isEmpty)) {
                              return 'Confirme su nueva contraseña.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 24),

                        // --- BOTONERA INFERIOR (Acciones) ---
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                              child: const Text('Cancelar'),
                            ),
                            const SizedBox(width: 12),
                            FilledButton.icon(
                              onPressed: _isLoading ? null : _handleSubmit,
                              icon: _isLoading
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined, size: 18),
                              label: const Text('Guardar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}