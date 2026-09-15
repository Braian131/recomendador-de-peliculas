import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/domain/entities/favorite_entity.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';
import 'package:movie_app/infra/repositories/favorite_repository_impl.dart';

final favoritesProvider =
    StateNotifierProvider<FavoriteStateNotifier, FavoriteState>((ref) {
  final repository = ref.read(favoriteRepositoryProvider);
  return FavoriteStateNotifier(
    repository: repository,
    sharedPreferences: ref.read(sharedPreferencesProvider),
  );
});

final favoriteRepositoryProvider = Provider((ref) {
  return FavoriteRepositoryImpl();
});

class FavoriteStateNotifier extends StateNotifier<FavoriteState> {
  final FavoriteRepository _repository;
  final SharedPreferencesHelper _sharedPreferences;

  FavoriteStateNotifier({
    required FavoriteRepository repository,
    required SharedPreferencesHelper sharedPreferences,
  })  : _repository = repository,
        _sharedPreferences = sharedPreferences,
        super(const FavoriteState.initial());

  Future<void> loadFavorites() async {
    final favorites = await _repository.getFavorites();
    state = FavoriteState.loaded(favorites);
  }

  Future<void> toggleFavorite(MovieEntity movie) async {
    final currentFavorites = state.maybeWhen(
      loaded: (favorites) => favorites,
      orElse: () => [],
    );

    final isCurrentlyFavorite =
        currentFavorites.any((f) => f.movie.id == movie.id);

    if (isCurrentlyFavorite) {
      await _repository.removeFavorite(movie.id);
      final updated =
          currentFavorites.where((f) => f.movie.id != movie.id).toList();
      state = FavoriteState.loaded(updated);
    } else {
      await _repository.addFavorite(movie);
      state = FavoriteState.loaded([...currentFavorites, FavoriteEntity(movie: movie)]);
    }
  }
}

class FavoriteState {
  final AuthStateStatus status;
  final List<FavoriteEntity> favorites;

  const FavoriteState.initial()
      : status = AuthStateStatus.unauthenticated,
        favorites = [];

  const FavoriteState.loaded(List<FavoriteEntity> favorites)
      : status = AuthStateStatus.unauthenticated,
        favorites = favorites;

  FavoriteState copyWith({
    AuthStateStatus? status,
    List<FavoriteEntity>? favorites,
  }) {
    return FavoriteState(
      status: status ?? this.status,
      favorites: favorites ?? this.favorites,
    );
  }
}

enum AuthStateStatus { unauthenticated, authenticated, loading }