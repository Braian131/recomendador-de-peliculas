import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';
import 'package:movie_app/domain/repositories/recommendation_repository_interface.dart';
import 'package:movie_app/features/auth/auth_provider.dart';

// Se pide al abrir la pantalla y de nuevo al cambiar de cuenta
final recommendationsProvider =
    StateNotifierProvider.autoDispose<RecommendationsStateNotifier, AsyncValue<List<MovieEntity>>>((ref) {
  ref.watch(authProvider.select((auth) => auth.isAuthenticated));
  return RecommendationsStateNotifier(
    repository: ref.watch(recommendationRepositoryProvider),
    favoriteRepository: ref.watch(favoriteRepositoryProvider),
  )..loadRecommendations();
});

class RecommendationsStateNotifier extends StateNotifier<AsyncValue<List<MovieEntity>>> {
  final RecommendationRepository _repository;
  final FavoriteRepository _favoriteRepository;

  RecommendationsStateNotifier({
    required RecommendationRepository repository,
    required FavoriteRepository favoriteRepository,
  })  : _repository = repository,
        _favoriteRepository = favoriteRepository,
        super(const AsyncValue.loading());

  Future<void> loadRecommendations() async {
    state = const AsyncValue.loading();
    final recommendations = await AsyncValue.guard(_repository.getRecommendations);
    if (mounted) state = recommendations;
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
      (movies) => [for (final m in movies) m.id == id ? m.copyWith(isFavorite: isFavorite) : m],
    );
  }

  /// Agrega una recomendación arriba de la lista. Devuelve null si ya estaba.
  Future<MovieEntity?> getNewRecommendation() async {
    final movie = await _repository.getNewRecommendation();
    if (!mounted) return movie;
    final movies = state.valueOrNull ?? [];
    if (movies.any((m) => m.id == movie.id)) return null;
    state = AsyncValue.data([movie, ...movies]);
    return movie;
  }
}
