import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/core/theme/app_colors.dart';
import 'package:movie_app/core/theme/app_theme.dart';
import 'package:movie_app/features/auth/auth_provider.dart';

class MainShell extends ConsumerStatefulWidget {
  final Widget child;

  const MainShell({super.key, required this.child});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _currentIndex = 0;

  static const _sections = [
    (route: '/home', label: 'Inicio', icon: Icons.home_outlined, activeIcon: Icons.home),
    (route: '/favorites', label: 'Favoritos', icon: Icons.favorite_outline, activeIcon: Icons.favorite),
    (
      route: '/recommendations',
      label: 'Para vos',
      icon: Icons.local_movies_outlined,
      activeIcon: Icons.local_movies
    ),
    (route: '/profile', label: 'Perfil', icon: Icons.person_outline, activeIcon: Icons.person),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final location = GoRouterState.of(context).matchedLocation;
    final index = _sections.indexWhere((s) => location.startsWith(s.route));
    if (index != -1) {
      _currentIndex = index;
    }
  }

  void _onTap(int index) {
    final loggedIn = ref.read(authProvider).isAuthenticated;

    if (index != 0 && !loggedIn) {
      context.push('/auth/login', extra: {'targetTab': index});
      return;
    }

    setState(() => _currentIndex = index);
    context.go(_sections[index].route);
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= kWideLayout;

    return Scaffold(
      body: isWide
          ? Column(
              children: [
                Theme(data: appTheme, child: _buildTopBar()),
                Expanded(child: widget.child),
              ],
            )
          : widget.child,
      bottomNavigationBar: isWide
          ? null
          : Theme(
              data: appTheme,
              child: NavigationBar(
                selectedIndex: _currentIndex,
                onDestinationSelected: _onTap,
                destinations: [
                  for (final s in _sections)
                    NavigationDestination(
                      icon: Icon(s.icon),
                      selectedIcon: Icon(s.activeIcon),
                      label: s.label,
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildTopBar() {
    return TextButtonTheme(
      // El fondo al pasar el mouse ocupa todo el alto de la barra
      data: TextButtonThemeData(
        style: appTheme.textButtonTheme.style!.copyWith(
          minimumSize: const WidgetStatePropertyAll(Size(64, 64)),
          // En computadoras, Flutter achica los botones si no se lo indica
          visualDensity: VisualDensity.standard,
          padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
          shape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
        ),
      ),
      child: Container(
        height: 64,
        padding: EdgeInsets.symmetric(horizontal: pageMargin(MediaQuery.sizeOf(context).width)),
        decoration: headerGradient(headerShade(0), headerShade(0.15)),
        child: Material(
          type: MaterialType.transparency,
          child: Row(
            children: [
              const AppBrand(),
              const SizedBox(width: 40),
              // Con letra muy grande las secciones se desplazan en vez de cortarse
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (i, s) in _sections.indexed)
                        Semantics(
                          selected: i == _currentIndex,
                          child: Container(
                            // Encima del botón, para no quitarle alto
                            foregroundDecoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  width: 3,
                                  color: i == _currentIndex ? AppColors.puntaje : Colors.transparent,
                                ),
                              ),
                            ),
                            child: TextButton(
                              onPressed: () => _onTap(i),
                              style: TextButton.styleFrom(
                                foregroundColor:
                                    i == _currentIndex ? AppColors.texto : AppColors.textoSecundario,
                              ),
                              child: Text(s.label),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const AccountActions(),
            ],
          ),
        ),
      ),
    );
  }
}

class AppBrand extends StatelessWidget {
  const AppBrand({super.key});

  @override
  Widget build(BuildContext context) {
    return const Text.rich(
      TextSpan(
        text: 'Movie',
        style: TextStyle(color: AppColors.marca),
        children: [TextSpan(text: 'App', style: TextStyle(color: AppColors.texto))],
      ),
      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
    );
  }
}

/// Entrar o crear cuenta; con sesión iniciada, cerrarla.
class AccountActions extends ConsumerWidget {
  const AccountActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(authProvider).isAuthenticated) {
      return TextButton(
        onPressed: () => ref.read(authProvider.notifier).logout(),
        child: const Text('Cerrar sesión'),
      );
    }
    return Wrap(
      children: [
        TextButton(
          onPressed: () => context.push('/auth/login'),
          child: const Text('Iniciar sesión'),
        ),
        TextButton(
          onPressed: () => context.push('/auth/register'),
          child: const Text('Crear cuenta'),
        ),
      ],
    );
  }
}
