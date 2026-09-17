import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/features/favorites/favorites_provider.dart';
import 'package:movie_app/widgets/movie_grid.dart';

class FavoritesPage extends ConsumerStatefulWidget {
  const FavoritesPage({super.key});

  @override
  ConsumerState<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends ConsumerState<FavoritesPage> {
  bool _hasLoaded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) {
        if (!_hasLoaded) {
          _hasLoaded = true;
          ref.read(favoritesProvider.notifier).loadFavorites();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final movies = ref.watch(favoritesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Favoritos')),
      body: movies.when(
        data: (movies) {
          if (movies.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.favorite_outline, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text(
                    'No tienes favoritos aún',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => context.go('/home'),
                    icon: const Icon(Icons.explore),
                    label: const Text('Explorar películas'),
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.read(favoritesProvider.notifier).loadFavorites(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: MovieGrid(
                movies: movies,
                onFavoriteTap: (movie) => ref.read(favoritesProvider.notifier).removeFavorite(movie.id),
                showFavoriteButton: true,
              ),
            ),
          );
        },
        loading: () => RefreshIndicator(
          onRefresh: () => ref.read(favoritesProvider.notifier).loadFavorites(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: const MovieGridSkeleton(),
          ),
        ),
        error: (error, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text('Error: $error', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.read(favoritesProvider.notifier).loadFavorites(),
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}