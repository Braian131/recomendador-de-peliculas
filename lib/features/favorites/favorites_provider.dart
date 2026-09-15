import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/domain/entities/favorite_entity.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';

final favoritesProvider = StateNotifierProvider<FavoritesStateNotifier, AsyncValue<List<FavoriteEntity>>>((ref) {
  final repository = ref.watch(favoriteRepositoryProvider);
  return FavoritesStateNotifier(repository: repository);
});

class FavoritesStateNotifier extends StateNotifier<AsyncValue<List<FavoriteEntity>>> {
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

  Future<void> removeFavorite(String movieId) async {
    final currentFavorites = state.value ?? [];
    final updated = currentFavorites.where((f) => f.movie.id != movieId).toList();
    state = AsyncValue.data(updated);

    try {
      await _repository.removeFavorite(movieId);
    } catch (e) {
      state = AsyncValue.data(currentFavorites);
      rethrow;
    }
  }
}