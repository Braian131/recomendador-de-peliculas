import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/domain/entities/movie_detail_entity.dart';
import 'package:movie_app/domain/repositories/movie_detail_repository_interface.dart';
import 'package:movie_app/infra/datasources/movie_detail_remote_data_source.dart';

class MovieDetailRepositoryImpl implements MovieDetailRepository {
  final MovieDetailRemoteDataSource _remoteDataSource;

  MovieDetailRepositoryImpl({
    required SharedPreferencesHelper sharedPreferences,
  }) : _remoteDataSource = MovieDetailRemoteDataSourceImpl(
          tokenGetter: sharedPreferences.getToken,
        );

  @override
  Future<MovieDetailEntity> getMovieDetail(int movieId) async {
    try {
      return await _remoteDataSource.getMovieDetail(movieId);
    } on Exception catch (e) {
      throw mapExceptionToFailure(e);
    }
  }
}