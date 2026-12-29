import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/auth_repository_interface.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';
import 'package:movie_app/domain/usecases/search_usecase.dart';
import 'package:movie_app/features/auth/auth_provider.dart';

// Se vuelve a pedir al entrar o salir, porque cambian los favoritos
final trendingProvider = FutureProvider<List<MovieEntity>>((ref) {
  ref.watch(authProvider.select((auth) => auth.isAuthenticated));
  return ref.watch(authRepositoryProvider).getTrendingMovies();
});

final homeProvider = StateNotifierProvider<HomeStateNotifier, AsyncValue<List<MovieEntity>>>((ref) {
  final searchUsecase = ref.watch(searchUsecaseProvider);
  final authRepository = ref.watch(authRepositoryProvider);
  final favoriteRepository = ref.watch(favoriteRepositoryProvider);
  return HomeStateNotifier(
    searchUsecase: searchUsecase,
    authRepository: authRepository,
    favoriteRepository: favoriteRepository,
  );
});

class HomeStateNotifier extends StateNotifier<AsyncValue<List<MovieEntity>>> {
  final SearchUsecase _searchUsecase;
  final FavoriteRepository _favoriteRepository;
  String _query = '';

  HomeStateNotifier({
    required SearchUsecase searchUsecase,
    required AuthRepository authRepository,
    required FavoriteRepository favoriteRepository,
  })  : _searchUsecase = searchUsecase,
        _favoriteRepository = favoriteRepository,
        super(const AsyncValue.data([]));

  Future<void> searchMovies(String query) async {
    _query = query.trim();
    if (_query.isEmpty) {
      state = const AsyncValue.data([]);
      return;
    }

    // Con resultados en pantalla, se dejan hasta que lleguen los nuevos
    const loading = AsyncLoading<List<MovieEntity>>();
    state = (state.valueOrNull ?? []).isEmpty ? loading : loading.copyWithPrevious(state);
    await refresh();
  }

  /// Repite la última búsqueda sin vaciar la pantalla.
  Future<void> refresh() async {
    final query = _query;
    if (query.isEmpty) return;

    final results = await AsyncValue.guard(() => _searchUsecase(query));
    // Una respuesta vieja no debe pisar la búsqueda actual
    if (mounted && query == _query) state = results;
  }

  Future<void> toggleFavorite(MovieEntity movie) async {
    final currentMovies = state.value ?? [];
    final index = currentMovies.indexWhere((m) => m.id == movie.id);
    if (index == -1) return;

    final currentMovie = currentMovies[index];
    final isFavorite = currentMovie.isFavorite;
    final updatedMovie = currentMovie.copyWith(isFavorite: !isFavorite);
    final updatedMovies = [...currentMovies];
    updatedMovies[index] = updatedMovie;
    state = AsyncValue.data(updatedMovies);

    try {
      if (isFavorite) {
        await _favoriteRepository.removeFavorite(movie.id);
      } else {
        await _favoriteRepository.addFavorite(movie);
      }
    } catch (e) {
      state = AsyncValue.data(currentMovies);
      rethrow;
    }
  }
}