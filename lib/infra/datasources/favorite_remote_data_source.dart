import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';

abstract class FavoriteRemoteDataSource {
  Future<List<MovieEntity>> getFavoriteMovies();
  Future<void> addFavorite(MovieEntity movie);
  Future<void> removeFavorite(int movieId);
}

class FavoriteRemoteDataSourceImpl implements FavoriteRemoteDataSource {
  final Dio _dio;

  FavoriteRemoteDataSourceImpl({Dio? dio, String? Function()? tokenGetter})
      : _dio = dio ?? createDioClient(tokenGetter: tokenGetter);

  @override
  Future<List<MovieEntity>> getFavoriteMovies() async {
    final response = await _dio.get(ApiConstants.favoritesGetEndpoint);
    if (response.data is List) {
      return (response.data as List)
          .map((json) => MovieEntity.favoriteFromMap(json))
          .toList();
    }
    return [];
  }

  @override
  Future<void> addFavorite(MovieEntity movie) async {
    await _dio.post(
      ApiConstants.favoritesPostEndpoint,
      data: {
        'user_id': '1',
        'movie_title': movie.title,
        'movie_id': movie.id,
      },
    );
  }

  @override
  Future<void> removeFavorite(int movieId) async {
    await _dio.delete('${ApiConstants.favoritesPostEndpoint}/$movieId');
  }
}