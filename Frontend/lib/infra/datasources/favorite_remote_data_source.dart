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
    try {
      final response = await _dio.get(ApiConstants.favoritesEndpoint);
      if (response.data is List) {
        return (response.data as List)
            .map((json) => MovieEntity.favoriteFromMap(json))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<void> addFavorite(MovieEntity movie) async {
    try {
      await _dio.post(
        ApiConstants.favoritesEndpoint,
        data: {
          'tmdb_id': movie.id,
        },
      );
    } on DioException catch (e) {
      // Ya estaba guardada: el resultado es el que se pidió
      if (e.response?.statusCode == 409) return;
      throw mapDioException(e);
    }
  }

  @override
  Future<void> removeFavorite(int movieId) async {
    try {
      await _dio.delete('${ApiConstants.favoritesEndpoint}/$movieId');
    } on DioException catch (e) {
      // Ya no estaba guardada
      if (e.response?.statusCode == 404) return;
      throw mapDioException(e);
    }
  }
}
