import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/core/services/snackbar_service.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/features/favorites/favorites_provider.dart';
import 'package:movie_app/widgets/movie_list_page.dart';
import 'package:movie_app/widgets/page_slivers.dart';

class FavoritesPage extends ConsumerWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MovieListPage(
      movies: ref.watch(favoritesProvider),
      title: 'Tus favoritos',
      subtitle: 'Las películas que guardaste. Las usamos para recomendarte otras.',
      searchHint: 'Buscá en tus favoritos…',
      empty: SliverMessage(
        Icons.favorite_border,
        'Todavía no guardaste ninguna película. Tocá el corazón en las que te gusten.',
        action: FilledButton(onPressed: () => context.go('/home'), child: const Text('Explorar películas')),
      ),
      onReload: () => ref.read(favoritesProvider.notifier).loadFavorites(),
      onFavoriteTap: (movie) => _toggleFavorite(context, ref, movie),
    );
  }

  Future<void> _toggleFavorite(BuildContext context, WidgetRef ref, MovieEntity movie) async {
    try {
      await ref.read(favoritesProvider.notifier).toggleFavorite(movie);
    } catch (e) {
      SnackbarService.showError('No se pudo actualizar “${movie.title}”: $e. Probá de nuevo.');
      return;
    }
    if (context.mounted) refreshFavorites(ref, movie.id, except: favoritesProvider);
  }
}
