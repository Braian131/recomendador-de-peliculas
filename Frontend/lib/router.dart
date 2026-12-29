import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/features/auth/auth_provider.dart';
import 'package:movie_app/features/auth/login_page.dart';
import 'package:movie_app/features/auth/register_page.dart';
import 'package:movie_app/features/favorites/favorites_page.dart';
import 'package:movie_app/features/home/home_page.dart';
import 'package:movie_app/features/home/main_shell.dart';
import 'package:movie_app/features/movie_detail/movie_detail_page.dart';
import 'package:movie_app/features/profile/profile_page.dart';
import 'package:movie_app/features/recommendations/recommendations_page.dart';

final _authChangeNotifier = _AuthChangeNotifier();

class _AuthChangeNotifier extends ChangeNotifier {
  _AuthChangeNotifier() {
    // We'll listen to auth changes via the provider in the app
  }

  void notifyAuthChanged() {
    notifyListeners();
  }
}

final GoRouter router = GoRouter(
  initialLocation: '/home',
  routes: [
    GoRoute(
      path: '/auth/login',
      name: 'login',
      builder: (context, state) => const LoginPage(),
    ),
    GoRoute(
      path: '/auth/register',
      name: 'register',
      builder: (context, state) => const RegisterPage(),
    ),
    ShellRoute(
      builder: (context, state, child) => MainShell(child: child),
      routes: [
        GoRoute(
          path: '/home',
          name: 'home',
          builder: (context, state) => const HomePage(),
        ),
        GoRoute(
          path: '/favorites',
          name: 'favorites',
          builder: (context, state) => const FavoritesPage(),
        ),
        GoRoute(
          path: '/recommendations',
          name: 'recommendations',
          builder: (context, state) => const RecommendationsPage(),
        ),
        GoRoute(
          path: '/profile',
          name: 'profile',
          builder: (context, state) => const ProfilePage(),
        ),
        GoRoute(
          path: '/movie/:id',
          name: 'movieDetail',
          redirect: (context, state) =>
              int.tryParse(state.pathParameters['id']!) == null ? '/home' : null,
          builder: (context, state) {
            final movieId = int.parse(state.pathParameters['id']!);
            return MovieDetailPage(movieId: movieId);
          },
        ),
      ],
    ),
  ],
  redirect: (context, state) {
    final container = ProviderScope.containerOf(context);
    final authState = container.read(authProvider);
    final loggedIn = authState.isAuthenticated;
    final location = state.matchedLocation;
    final isProtected = ['/favorites', '/recommendations', '/profile']
        .any((p) => location.startsWith(p));

    if (!loggedIn && isProtected) return '/auth/login';
    return null;
  },
  refreshListenable: _authChangeNotifier,
);

// Provider to notify router of auth changes
final authRouterNotifierProvider = Provider<void>((ref) {
  ref.listen(authProvider, (_, __) {
    _authChangeNotifier.notifyAuthChanged();
  });
});