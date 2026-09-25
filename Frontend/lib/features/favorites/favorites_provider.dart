import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';

final favoritesProvider = StateNotifierProvider<FavoritesStateNotifier, AsyncValue<List<MovieEntity>>>((ref) {
  final repository = ref.watch(favoriteRepositoryProvider);
  return FavoritesStateNotifier(repository: repository);
});

class FavoritesStateNotifier extends StateNotifier<AsyncValue<List<MovieEntity>>> {
  final FavoriteRepository _repository;

  FavoritesStateNotifier({required FavoriteRepository repository})
      : _repository = repository,
        super(const AsyncValue.data([]));

  Future<void> loadFavorites() async {
    state = const AsyncValue.loading();
    try {
      final favorites = await _repository.getFavorites();
      state = AsyncValue.data(favorites);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> removeFavorite(int movieId) async {
    try {
      await _repository.removeFavorite(movieId);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> toggleFavorite(MovieEntity movie) async {
    final currentFavorites = state.value ?? [];
    final index = currentFavorites.indexWhere((m) => m.id == movie.id);
    if (index == -1) return;

    final currentMovie = currentFavorites[index];
    final isFavorite = currentMovie.isFavorite;

    final updatedMovie = currentMovie.copyWith(isFavorite: !isFavorite);
    final updatedFavorites = [...currentFavorites];
    updatedFavorites[index] = updatedMovie;
    state = AsyncValue.data(updatedFavorites);

    try {
      if (isFavorite) {
        await _repository.removeFavorite(movie.id);
      } else {
        await _repository.addFavorite(movie);
      }
    } catch (e) {
      state = AsyncValue.data(currentFavorites);
      rethrow;
    }
  }
}