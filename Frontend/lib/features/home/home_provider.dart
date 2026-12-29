import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';
import 'package:movie_app/domain/usecases/search_usecase.dart';
import 'package:movie_app/features/auth/auth_provider.dart';

// Se vuelve a pedir al entrar o salir, porque cambian los favoritos
final trendingProvider = FutureProvider<List<MovieEntity>>((ref) {
  ref.watch(authProvider.select((auth) => auth.isAuthenticated));
  return ref.watch(authRepositoryProvider).getTrendingMovies();
});

/// Resultados de la búsqueda, o null si todavía no hubo ninguna.
final homeProvider = StateNotifierProvider<HomeStateNotifier, AsyncValue<List<MovieEntity>?>>((ref) {
  final searchUsecase = ref.watch(searchUsecaseProvider);
  final favoriteRepository = ref.watch(favoriteRepositoryProvider);
  return HomeStateNotifier(
    searchUsecase: searchUsecase,
    favoriteRepository: favoriteRepository,
  );
});

class HomeStateNotifier extends StateNotifier<AsyncValue<List<MovieEntity>?>> {
  final SearchUsecase _searchUsecase;
  final FavoriteRepository _favoriteRepository;
  String _query = '';

  /// La búsqueda que se ve en pantalla, que puede ser anterior a la que está en curso.
  String shownQuery = '';

  HomeStateNotifier({
    required SearchUsecase searchUsecase,
    required FavoriteRepository favoriteRepository,
  })  : _searchUsecase = searchUsecase,
        _favoriteRepository = favoriteRepository,
        super(const AsyncValue.data(null));

  Future<void> searchMovies(String query) async {
    _query = query.trim();
    if (_query.isEmpty) {
      state = const AsyncValue.data(null);
      return;
    }

    // Lo que mostró la búsqueda anterior se deja hasta que llegue la nueva
    state = const AsyncLoading<List<MovieEntity>?>().copyWithPrevious(state);
    await refresh();
  }

  /// Repite la última búsqueda sin vaciar la pantalla.
  Future<void> refresh() async {
    final query = _query;
    if (query.isEmpty) return;

    final results = await AsyncValue.guard(() => _searchUsecase(query));
    // Una respuesta vieja no debe pisar la búsqueda actual
    if (mounted && query == _query) {
      shownQuery = query;
      state = results;
    }
  }

  Future<void> toggleFavorite(MovieEntity movie) async {
    _setFavorite(movie.id, !movie.isFavorite);
    try {
      if (movie.isFavorite) {
        await _favoriteRepository.removeFavorite(movie.id);
      } else {
        await _favoriteRepository.addFavorite(movie);
      }
    } catch (e) {
      _setFavorite(movie.id, movie.isFavorite);
      rethrow;
    }
  }

  void _setFavorite(int id, bool isFavorite) {
    if (!mounted) return;
    state = state.whenData(
      (movies) => movies?.map((m) => m.id == id ? m.copyWith(isFavorite: isFavorite) : m).toList(),
    );
  }
}
