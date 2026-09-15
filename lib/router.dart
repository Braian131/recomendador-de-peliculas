import 'package:go_router/go_router.dart';
import 'package:movie_app/features/auth/login_page.dart';
import 'package:movie_app/features/home/home_page.dart';
import 'package:movie_app/features/favorites/favorites_page.dart';
import 'package:movie_app/features/recommendations/recommendations_page.dart';

final GoRouter router = GoRouter(
  routes: [
    GoRoute(
      path: '/auth/login',
      name: AuthRoute.login.name,
      builder: (context, state) => const LoginPage(),
    ),
    GoRoute(
      path: '/home',
      name: HomeRoute.home.name,
      builder: (context, state) => const HomePage(),
    ),
    GoRoute(
      path: '/favorites',
      name: FavoritesRoute.favorites.name,
      builder: (context, state) => const FavoritesPage(),
    ),
    GoRoute(
      path: '/recommendations',
      name: RecommendationsRoute.recommendations.name,
      builder: (context, state) => const RecommendationsPage(),
    ),
  ],
  initialLocation: '/auth/login',
);

enum AuthRoute { login }
enum HomeRoute { home }
enum FavoritesRoute { favorites }
enum RecommendationsRoute { recommendations }