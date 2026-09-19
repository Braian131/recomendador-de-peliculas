import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';
import 'package:movie_app/domain/repositories/recommendation_repository_interface.dart';

final recommendationsProvider = StateNotifierProvider<RecommendationsStateNotifier, AsyncValue<List<MovieEntity>>>((ref) {
  final repository = ref.watch(recommendationRepositoryProvider);
  final favoriteRepository = ref.watch(favoriteRepositoryProvider);
  return RecommendationsStateNotifier(
    repository: repository,
    favoriteRepository: favoriteRepository,
  );
});

class RecommendationsStateNotifier extends StateNotifier<AsyncValue<List<MovieEntity>>> {
  final RecommendationRepository _repository;
  final FavoriteRepository _favoriteRepository;

  RecommendationsStateNotifier({
    required RecommendationRepository repository,
    required FavoriteRepository favoriteRepository,
  })  : _repository = repository,
        _favoriteRepository = favoriteRepository,
        super(const AsyncValue.data([]));

  Future<void> loadRecommendations() async {
    state = const AsyncValue.loading();
    try {
      final recommendations = await _repository.getRecommendations();
      state = AsyncValue.data(recommendations);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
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

  Future<void> getNewRecommendation() async {
    final currentMovies = state.value ?? [];
    try {
      final newMovie = await _repository.getNewRecommendation();

      // Deduplicate: don't add if already in list
      if (currentMovies.any((m) => m.id == newMovie.id)) return;

      final updatedMovies = [newMovie, ...currentMovies];
      state = AsyncValue.data(updatedMovies);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }
}