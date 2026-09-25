import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/recommendation_repository_interface.dart';
import 'package:movie_app/infra/datasources/recommendation_remote_data_source.dart';

class RecommendationRepositoryImpl
    implements RecommendationRepository {
  final RecommendationRemoteDataSource _dataSource;

  RecommendationRepositoryImpl(
      {RecommendationRemoteDataSource? dataSource, SharedPreferencesHelper? sharedPreferences})
      : _dataSource = dataSource ?? RecommendationRemoteDataSourceImpl(tokenGetter: () => sharedPreferences?.getToken());

  @override
  Future<List<MovieEntity>> getRecommendations() async {
    try {
      return await _dataSource.getRecommendations();
    } on Exception catch (e) {
      throw mapExceptionToFailure(e);
    }
  }

  @override
  Future<MovieEntity> getNewRecommendation() async {
    try {
      return await _dataSource.getNewRecommendation();
    } on Exception catch (e) {
      throw mapExceptionToFailure(e);
    }
  }
}