import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/domain/entities/movie_detail_entity.dart';

abstract class MovieDetailRemoteDataSource {
  Future<MovieDetailEntity> getMovieDetail(int movieId);
}

class MovieDetailRemoteDataSourceImpl implements MovieDetailRemoteDataSource {
  final Dio _dio;

  MovieDetailRemoteDataSourceImpl({Dio? dio, String? Function()? tokenGetter})
      : _dio = dio ?? createDioClient(tokenGetter: tokenGetter);

  @override
  Future<MovieDetailEntity> getMovieDetail(int movieId) async {
    try {
      final response = await _dio.get(
        '${ApiConstants.movieDetailEndpoint}/$movieId',
      );
      return MovieDetailEntity.fromJson(response.data);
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