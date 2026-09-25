import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/auth_repository_interface.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';
import 'package:movie_app/domain/usecases/search_usecase.dart';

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

  HomeStateNotifier({
    required SearchUsecase searchUsecase,
    required AuthRepository authRepository,
    required FavoriteRepository favoriteRepository,
  })  : _searchUsecase = searchUsecase,
        _favoriteRepository = favoriteRepository,
        super(const AsyncValue.data([]));

  Future<void> searchMovies(String query) async {
    if (query.trim().isEmpty) {
      state = const AsyncValue.data([]);
      return;
    }

    state = const AsyncValue.loading();
    try {
      final results = await _searchUsecase(query.trim());
      state = AsyncValue.data(results);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> toggleFavorite(MovieEntity movie, List<MovieEntity> favorites) async {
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