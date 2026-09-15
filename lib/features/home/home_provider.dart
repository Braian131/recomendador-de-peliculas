import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/auth_repository_interface.dart';
import 'package:movie_app/infra/repositories/auth_repository_impl.dart';

final homeProvider =
    StateNotifierProvider<HomeStateNotifier, HomeState>((ref) {
  final repository = ref.read(authRepositoryProvider);
  return HomeStateNotifier(
    repository: repository,
    sharedPreferences: ref.read(sharedPreferencesProvider),
  );
});

final searchQueryProvider = StateProvider<String>((ref) => '');

class HomeStateNotifier extends StateNotifier<HomeState> {
  final AuthRepository _repository;
  final SharedPreferencesHelper _sharedPreferences;

  HomeStateNotifier({
    required AuthRepository repository,
    required SharedPreferencesHelper sharedPreferences,
  })  : _repository = repository,
        _sharedPreferences = sharedPreferences,
        super(const HomeState.initial());

  Future<void> searchMovies(String query) async {
    state = const HomeState.loading();
    final results = await _repository.searchMovies(query);
    state = HomeState.success(results);
  }

  Future<void> toggleFavorite(MovieEntity movie) async {
    final currentFavorites = state.favorites;
    final isCurrentlyFavorite =
        currentFavorites.any((m) => m.id == movie.id);

    if (isCurrentlyFavorite) {
      final updated =
          currentFavorites.where((m) => m.id != movie.id).toList();
      await _repository.toggleFavoriteMovie(movie);
      state = state.copyWith(favorites: updated);
    } else {
      await _repository.toggleFavoriteMovie(movie);
      state = state.copyWith(favorites: [movie, ...currentFavorites]);
    }
  }

  Future<List<MovieEntity>> getFavorites() async {
    return await _repository.getFavoriteMovies();
  }
}

class HomeState {
  final AuthStateStatus status;
  final List<MovieEntity> movies;
  final List<MovieEntity> favorites;

  const HomeState.initial()
      : status = AuthStateStatus.unauthenticated,
        movies = [],
        favorites = [];

  const HomeState.loading()
      : status = AuthStateStatus.loading,
        movies = [],
        favorites = [];

  const HomeState.success(List<MovieEntity> movies)
      : status = AuthStateStatus.unauthenticated,
        movies = movies,
        favorites = [];

  const HomeState.favorites(List<MovieEntity> favorites)
      : status = AuthStateStatus.unauthenticated,
        movies = [],
        favorites = favorites;

  HomeState copyWith({
    AuthStateStatus? status,
    List<MovieEntity>? movies,
    List<MovieEntity>? favorites,
  }) {
    return HomeState(
      status: status ?? this.status,
      movies: movies ?? this.movies,
      favorites: favorites ?? this.favorites,
    );
  }
}

enum AuthStateStatus { unauthenticated, authenticated, loading }