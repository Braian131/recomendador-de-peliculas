import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/core/services/snackbar_service.dart';
import 'package:movie_app/features/auth/auth_form.dart';
import 'package:movie_app/features/auth/auth_provider.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      await ref.read(authProvider.notifier).register(
            _usernameController.text.trim(),
            _passwordController.text,
          );
      if (mounted) {
        final user = ref.read(authProvider).user;
        SnackbarService.showSuccess('Cuenta creada. ¡Hola, ${user?.username}!');
        context.go('/home');
      }
    } catch (e) {
      if (mounted) {
        SnackbarService.showError('No se pudo crear la cuenta: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthForm(
      formKey: _formKey,
      title: 'Creá tu cuenta',
      submitLabel: 'Registrarme',
      isLoading: _isLoading,
      onSubmit: _register,
      switchQuestion: '¿Ya tenés cuenta?',
      switchLabel: 'Iniciá sesión',
      onSwitch: () => context.pushReplacement('/auth/login'),
      fields: [
        TextFormField(
          controller: _usernameController,
          autofillHints: const [AutofillHints.newUsername],
          decoration: const InputDecoration(labelText: 'Usuario', prefixIcon: Icon(Icons.person_outline)),
          validator: (value) {
            if (value == null || value.trim().isEmpty) return 'Ingresá un usuario';
            if (value.trim().length < 3) return 'Mínimo 3 caracteres';
            return null;
          },
          textInputAction: TextInputAction.next,
        ),
        PasswordField(
          controller: _passwordController,
          autofillHint: AutofillHints.newPassword,
          validator: (value) {
            if (value == null || value.isEmpty) return 'Ingresá una contraseña';
            if (value.length < 6) return 'Mínimo 6 caracteres';
            return null;
          },
        ),
        PasswordField(
          controller: _confirmPasswordController,
          label: 'Confirmar contraseña',
          autofillHint: AutofillHints.newPassword,
          validator: (value) {
            if (value == null || value.isEmpty) return 'Confirmá tu contraseña';
            if (value != _passwordController.text) return 'Las contraseñas no coinciden';
            return null;
          },
          onSubmit: _register,
        ),
      ],
    );
  }
}
