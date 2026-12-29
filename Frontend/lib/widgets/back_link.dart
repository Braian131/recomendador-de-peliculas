import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Vuelve a la pantalla anterior, o al inicio si se entró directo por la dirección.
class BackLink extends StatelessWidget {
  const BackLink({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      // Alinea la flecha, y no el borde del botón, con el resto del contenido
      child: Transform.translate(
        offset: const Offset(-12, 0),
        child: TextButton.icon(
          onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
          icon: const Icon(Icons.arrow_back, size: 20),
          label: const Text('Volver'),
        ),
      ),
    );
  }
}
