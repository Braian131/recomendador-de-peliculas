import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/domain/entities/favorite_entity.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';
import 'package:movie_app/infra/datasources/favorite_remote_data_source.dart';

class FavoriteRepositoryImpl implements FavoriteRepository {
  final FavoriteRemoteDataSource _dataSource;
  SharedPreferencesHelper? _sharedPreferences;

  FavoriteRepositoryImpl({FavoriteRemoteDataSource? dataSource})
      : _dataSource = dataSource ?? FavoriteRemoteDataSourceImpl();

  SharedPreferencesHelper get sharedPreferences {
    _sharedPreferences ??= SharedPreferencesHelper();
    return _sharedPreferences;
  }

  @override
  Future<List<FavoriteEntity>> getFavorites() async {
    return await _dataSource.getFavoriteMovies();
  }

  @override
  Future<void> addFavorite(MovieEntity movie) async {
    await _dataSource.addFavorite(movie);
    await sharedPreferences.saveFavorite(movie.id);
  }

  @override
  Future<void> removeFavorite(String movieId) async {
    await _dataSource.removeFavorite(movieId);
    await sharedPreferences.removeFavorite(movieId);
  }
}