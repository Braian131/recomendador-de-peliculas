import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/domain/entities/recommendation_entity.dart';
import 'package:movie_app/domain/repositories/recommendation_repository_interface.dart';
import 'package:movie_app/infra/datasources/recommendation_remote_data_source.dart';

class RecommendationRepositoryImpl
    implements RecommendationRepository {
  final RecommendationRemoteDataSource _dataSource;
  SharedPreferencesHelper? _sharedPreferences;

  RecommendationRepositoryImpl(
      {RecommendationRemoteDataSource? dataSource})
      : _dataSource = dataSource ?? RecommendationRemoteDataSourceImpl();

  SharedPreferencesHelper get sharedPreferences {
    _sharedPreferences ??= SharedPreferencesHelper();
    return _sharedPreferences;
  }

  @override
  Future<RecommendationEntity> generateRecommendations(String userId) async {
    return await _dataSource.generateRecommendations(userId);
  }

  @override
  Future<RecommendationEntity> getRecommendations(String id) async {
    return await _dataSource.getRecommendations(id);
  }
}