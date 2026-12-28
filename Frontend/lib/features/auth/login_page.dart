import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/core/services/snackbar_service.dart';
import 'package:movie_app/features/auth/auth_form.dart';
import 'package:movie_app/features/auth/auth_provider.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      await ref.read(authProvider.notifier).login(
            _usernameController.text.trim(),
            _passwordController.text,
          );
      if (mounted) {
        final user = ref.read(authProvider).user;
        SnackbarService.showSuccess('¡Hola, ${user?.username}!');

        final extra = GoRouterState.of(context).extra as Map<String, dynamic>?;
        final returnTo = extra?['returnTo'] as String?;
        final movieId = extra?['movieId'] as int?;
        final targetTab = extra?['targetTab'] as int?;

        if (returnTo == 'movieDetail' && movieId != null) {
          context.go('/movie/$movieId');
        } else if (targetTab != null) {
          const routes = ['/home', '/favorites', '/recommendations', '/profile'];
          if (targetTab >= 0 && targetTab < routes.length) {
            context.go(routes[targetTab]);
          } else {
            context.go('/home');
          }
        } else {
          context.go('/home');
        }
      }
    } catch (e) {
      if (mounted) {
        SnackbarService.showError('No se pudo iniciar sesión: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthForm(
      formKey: _formKey,
      title: 'Iniciá sesión para continuar',
      submitLabel: 'Iniciar sesión',
      isLoading: _isLoading,
      onSubmit: _login,
      switchQuestion: '¿No tenés cuenta?',
      switchLabel: 'Registrate',
      onSwitch: () => context.pushReplacement('/auth/register'),
      fields: [
        TextFormField(
          controller: _usernameController,
          autofillHints: const [AutofillHints.username],
          decoration: const InputDecoration(labelText: 'Usuario', prefixIcon: Icon(Icons.person_outline)),
          validator: (value) {
            if (value == null || value.trim().isEmpty) return 'Ingresá tu usuario';
            return null;
          },
          textInputAction: TextInputAction.next,
        ),
        PasswordField(
          controller: _passwordController,
          autofillHint: AutofillHints.password,
          validator: (value) {
            if (value == null || value.isEmpty) return 'Ingresá tu contraseña';
            if (value.length < 6) return 'Mínimo 6 caracteres';
            return null;
          },
          onSubmit: _login,
        ),
      ],
    );
  }
}
