import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/errors/app_error.dart';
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
      final response = await _dio.get(ApiConstants.favoritesGetEndpoint);
      if (response.data is List) {
        return (response.data as List)
            .map((json) => MovieEntity.favoriteFromMap(json))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  @override
  Future<void> addFavorite(MovieEntity movie) async {
    try {
      await _dio.post(
        ApiConstants.favoritesPostEndpoint,
        data: {
          'tmdb_id': movie.id,
        },
      );
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  @override
  Future<void> removeFavorite(int movieId) async {
    try {
      await _dio.delete('${ApiConstants.favoritesPostEndpoint}/$movieId');
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Exception _mapDioException(DioException e) {
    final statusCode = e.response?.statusCode;
    final message = e.response?.data?['message'] ?? e.response?.data?['error'] ?? e.message ?? 'Error desconocido';
    
    switch (statusCode) {
      case 401:
        return AuthException(message);
      case 400:
      case 404:
      case 409:
      case 422:
      case 500:
      case 502:
      case 503:
        return ServerException(message, e, statusCode);
      default:
        if (e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.sendTimeout ||
            e.type == DioExceptionType.connectionError) {
          return NetworkException(message, e);
        }
        return ServerException(message, e, statusCode);
    }
  }
}