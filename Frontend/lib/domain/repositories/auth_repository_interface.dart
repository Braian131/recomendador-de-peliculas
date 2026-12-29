import 'package:movie_app/domain/entities/user_entity.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';

abstract class AuthRepository {
  Future<UserEntity> login(String username, String password);
  Future<UserEntity> register(String username, String password);
  Future<void> logout();
  bool get isLoggedIn;
  Future<List<MovieEntity>> searchMovies(String query);
  Future<List<MovieEntity>> getTrendingMovies();
  Future<void> toggleFavoriteMovie(MovieEntity movie);
  Future<List<MovieEntity>> getFavoriteMovies();
}