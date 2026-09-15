import 'package:movie_app/domain/entities/favorite_entity.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';

abstract class FavoriteRepository {
  Future<List<FavoriteEntity>> getFavorites();
  Future<void> addFavorite(MovieEntity movie);
  Future<void> removeFavorite(String movieId);
}