import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';

class ToggleFavoriteUsecase {
  final FavoriteRepository _repository;

  ToggleFavoriteUsecase({required FavoriteRepository repository})
      : _repository = repository;

  Future<void> call(int movieId, bool isFavorite) async {
    if (isFavorite) {
      await _repository.removeFavorite(movieId);
    } else {
      final movie = MovieEntity(
        id: movieId,
        title: '',
        isFavorite: true,
      );
      await _repository.addFavorite(movie);
    }
  }
}