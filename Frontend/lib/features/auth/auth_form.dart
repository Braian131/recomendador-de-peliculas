import 'package:flutter/material.dart';
import 'package:movie_app/core/theme/app_colors.dart';
import 'package:movie_app/core/theme/app_theme.dart';
import 'package:movie_app/features/home/main_shell.dart';
import 'package:movie_app/widgets/back_link.dart';

/// Formulario centrado que comparten el inicio de sesión y el registro.
class AuthForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final String title;
  final List<Widget> fields;
  final String submitLabel;
  final bool isLoading;
  final VoidCallback onSubmit;
  final String switchQuestion;
  final String switchLabel;
  final VoidCallback onSwitch;

  const AuthForm({
    super.key,
    required this.formKey,
    required this.title,
    required this.fields,
    required this.submitLabel,
    required this.isLoading,
    required this.onSubmit,
    required this.switchQuestion,
    required this.switchLabel,
    required this.onSwitch,
  });

  @override
  Widget build(BuildContext context) {
    final margin = pageMargin(MediaQuery.sizeOf(context).width);

    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 360,
            child: DecoratedBox(decoration: headerGradient(headerShade(0), headerShade(1))),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(padding: EdgeInsets.fromLTRB(margin, 12, margin, 0), child: const BackLink()),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: AutofillGroup(
                          child: Form(
                            key: formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Center(child: AppBrand(fontSize: 36)),
                                const SizedBox(height: 8),
                                Semantics(
                                  header: true,
                                  child: Text(
                                    title,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 16, color: AppColors.textoSecundario),
                                  ),
                                ),
                                const SizedBox(height: 32),
                                for (final field in fields) ...[field, const SizedBox(height: 16)],
                                const SizedBox(height: 8),
                                FilledButton(
                                  onPressed: isLoading ? null : onSubmit,
                                  child: isLoading
                                      ? const SizedBox.square(
                                          dimension: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.sobreAcento,
                                            semanticsLabel: 'Enviando…',
                                          ),
                                        )
                                      : Text(submitLabel),
                                ),
                                const SizedBox(height: 16),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(switchQuestion,
                                        style: const TextStyle(color: AppColors.textoSecundario)),
                                    TextButton(onPressed: onSwitch, child: Text(switchLabel)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Campo de contraseña con un botón para verla.
class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String autofillHint;
  final String? Function(String?) validator;

  /// Si es null, la tecla Enter pasa al campo siguiente.
  final VoidCallback? onSubmit;

  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'Contraseña',
    required this.autofillHint,
    required this.validator,
    this.onSubmit,
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscure,
      autofillHints: [widget.autofillHint],
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
          tooltip: _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
      validator: widget.validator,
      textInputAction: widget.onSubmit == null ? TextInputAction.next : TextInputAction.done,
      onFieldSubmitted: widget.onSubmit == null ? null : (_) => widget.onSubmit!(),
    );
  }
}
