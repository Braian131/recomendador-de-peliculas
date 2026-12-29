import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';

abstract class RecommendationRemoteDataSource {
  Future<List<MovieEntity>> getRecommendations();
  Future<MovieEntity> getNewRecommendation();
}

class RecommendationRemoteDataSourceImpl
    implements RecommendationRemoteDataSource {
  final Dio _dio;

  RecommendationRemoteDataSourceImpl({Dio? dio, String? Function()? tokenGetter})
      : _dio = dio ?? createDioClient(tokenGetter: tokenGetter);

  @override
  Future<List<MovieEntity>> getRecommendations() async {
    try {
      final response = await _dio.get(
        ApiConstants.recommendationsEndpoint,
      );
      final data = response.data;
      if (data == null) return [];
      final List<dynamic> list = data;
      return list.map((json) => MovieEntity.fromJson(json)).toList();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<MovieEntity> getNewRecommendation() async {
    try {
      final response = await _dio.post(
        ApiConstants.recommendationsEndpoint,
        // El backend espera a la IA hasta 60 segundos
        options: Options(receiveTimeout: const Duration(seconds: 70)),
      );
      if (response.statusCode == 202) {
        throw ServerException('está tardando más de lo normal, probá de nuevo en un rato');
      }
      return MovieEntity.fromJson(response.data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
