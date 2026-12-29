import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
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
      throw mapDioException(e);
    }
  }
}
