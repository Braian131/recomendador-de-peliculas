import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/domain/entities/recommendation_entity.dart';
import 'package:movie_app/domain/repositories/recommendation_repository_interface.dart';
import 'package:movie_app/infra/datasources/recommendation_remote_data_source.dart';

class RecommendationRepositoryImpl
    implements RecommendationRepository {
  final RecommendationRemoteDataSource _dataSource;
  late final SharedPreferencesHelper _sharedPreferences;

  RecommendationRepositoryImpl(
      {RecommendationRemoteDataSource? dataSource, SharedPreferencesHelper? sharedPreferences})
      : _dataSource = dataSource ?? RecommendationRemoteDataSourceImpl(tokenGetter: () => sharedPreferences?.getToken()),
        _sharedPreferences = sharedPreferences ?? SharedPreferencesHelper();

  @override
  Future<RecommendationEntity> generateRecommendations(String userId) async {
    return await _dataSource.generateRecommendations(userId);
  }

  @override
  Future<RecommendationEntity> getRecommendations(String id) async {
    return await _dataSource.getRecommendations(id);
  }
}