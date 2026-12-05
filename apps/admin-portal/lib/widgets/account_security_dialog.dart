// apps/admin-portal/lib/widgets/dashboard_bottom_bar.dart

import 'package:flutter/material.dart';
import '../models/auth_models.dart';
import '../repositories/auth_repository.dart';

/// Modal interactivo para actualización de credenciales y seguridad del operador
class AccountSecurityDialog extends StatefulWidget {
  final AuthRepository authRepository;
  final VoidCallback? onCredentialsUpdated;

  const AccountSecurityDialog({
    super.key,
    required this.authRepository,
    this.onCredentialsUpdated,
  });

  static Future<void> show(
    BuildContext context, {
    required AuthRepository authRepository,
    VoidCallback? onCredentialsUpdated,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccountSecurityDialog(
        authRepository: authRepository,
        onCredentialsUpdated: onCredentialsUpdated,
      ),
    );
  }

  @override
  State<AccountSecurityDialog> createState() => _AccountSecurityDialogState();
}

class _AccountSecurityDialogState extends State<AccountSecurityDialog> {
  final _formKey = GlobalKey<FormState>();

  final _currentPasswordController = TextEditingController();
  final _emailController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLoading = false;
  bool _isFetchingProfile = true;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _loadCurrentProfile();
  }

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _emailController.dispose();
    _fullNameController.dispose();
    _displayNameController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

// <!> Comentame mejor las fuciones queno se que hace nada o los voisd por lo menos 
// <!> Error: The method 'getProfile' isn't defined for the type 'AuthRepository'.
// Try correcting the name to the name of an existing method, or defining a method named 'getProfile'.
  Future<void> _loadCurrentProfile() async {
    try {
      final profile = await widget.authRepository.getProfile();
      if (!mounted) return;
      setState(() {
        _emailController.text = profile.email;
        _fullNameController.text = profile.nombre;
        _displayNameController.text = profile.nombreMostrar;
        _isFetchingProfile = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isFetchingProfile = false);
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    final newPass = _newPasswordController.text;
    final confirmPass = _confirmPasswordController.text;

    if (newPass.isNotEmpty && newPass != confirmPass) {
      _showSnackBar('Las contraseñas nuevas no coinciden.', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final request = UpdateCredentialsRequest(
        passwordActual: _currentPasswordController.text,
        nuevoEmail: _emailController.text.trim(),
        nuevoNombre: _fullNameController.text.trim(),
        nuevoNombreMostrar: _displayNameController.text.trim(),
        nuevaPassword: newPass.isNotEmpty ? newPass : null,
      );
    // <!>Error: The method 'updateCredentials' isn't defined for the type 'AuthRepository'.
// Try correcting the name to the name of an existing method, or defining a method named 'updateCredentials'.
      await widget.authRepository.updateCredentials(request);

      if (!mounted) return;
      Navigator.of(context).pop();

      _showSnackBar('Credenciales actualizadas exitosamente.');
      widget.onCredentialsUpdated?.call();
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(e.toString().replaceAll('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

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
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: _isFetchingProfile
              ? const SizedBox(
                  height: 180,
                  child: Center(child: CircularProgressIndicator()),
                )
              : Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Encabezado
                        Row(
                          children: [
                            Icon(Icons.shield_outlined, color: colorScheme.primary, size: 28),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Seguridad de la Cuenta',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Actualice sus datos de acceso o contraseña ingresando su clave actual para confirmar.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const Divider(height: 24),

                        // Contraseña Actual (Requerida)
                        TextFormField(
                          controller: _currentPasswordController,
                          obscureText: _obscureCurrent,
                          decoration: InputDecoration(
                            labelText: 'Contraseña Actual *',
                            prefixIcon: const Icon(Icons.key),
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
                        const SizedBox(height: 16),

                        // Nuevo Email / Usuario
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Usuario / Email de Acceso',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (value) {
                            if (value != null && value.trim().isNotEmpty && value.trim().length < 3) {
                              return 'Mínimo 3 caracteres sin espacios.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Nombre Completo & Alias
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
                                  prefixIcon: Icon(Icons.face),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        Text(
                          'Cambio de Contraseña (Opcional)',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Nueva Contraseña
                        TextFormField(
                          controller: _newPasswordController,
                          obscureText: _obscureNew,
                          decoration: InputDecoration(
                            labelText: 'Nueva Contraseña',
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
                        const SizedBox(height: 16),

                        // Confirmar Contraseña
                        TextFormField(
                          controller: _confirmPasswordController,
                          obscureText: _obscureConfirm,
                          decoration: InputDecoration(
                            labelText: 'Confirmar Nueva Contraseña',
                            prefixIcon: const Icon(Icons.lock_reset),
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
                        const SizedBox(height: 28),

                        // Acciones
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
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.save_outlined),
                              label: const Text('Guardar Cambios'),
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