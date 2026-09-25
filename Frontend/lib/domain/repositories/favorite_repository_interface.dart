import 'package:movie_app/domain/entities/movie_entity.dart';

abstract class FavoriteRepository {
  Future<List<MovieEntity>> getFavorites();
  Future<void> addFavorite(MovieEntity movie);
  Future<void> removeFavorite(int movieId);
  Future<void> toggleFavorite(MovieEntity movie, List<MovieEntity> currentFavorites);
}