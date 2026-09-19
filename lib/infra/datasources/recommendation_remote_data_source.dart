import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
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
    final response = await _dio.get(
      ApiConstants.recommendationsGetEndpoint,
    );
    final data = response.data;
    if (data == null) return [];
    final List<dynamic> list = data;
    return list.map((json) => MovieEntity.fromJson(json)).toList();
  }

  @override
  Future<MovieEntity> getNewRecommendation() async {
    final response = await _dio.get(
      ApiConstants.recommendationsNewEndpoint,
    );
    return MovieEntity.fromJson(response.data);
  }
}