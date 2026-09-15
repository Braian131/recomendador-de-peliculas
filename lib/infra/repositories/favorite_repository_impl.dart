import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/domain/entities/favorite_entity.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';
import 'package:movie_app/infra/datasources/favorite_remote_data_source.dart';

class FavoriteRepositoryImpl implements FavoriteRepository {
  final FavoriteRemoteDataSource _dataSource;

  FavoriteRepositoryImpl({FavoriteRemoteDataSource? dataSource, SharedPreferencesHelper? sharedPreferences})
      : _dataSource = dataSource ?? FavoriteRemoteDataSourceImpl(tokenGetter: () => sharedPreferences?.getToken());

  @override
  Future<List<FavoriteEntity>> getFavorites() async {
    return await _dataSource.getFavoriteMovies();
  }

  @override
  Future<void> addFavorite(MovieEntity movie) async {
    await _dataSource.addFavorite(movie);
  }

  @override
  Future<void> removeFavorite(String movieId) async {
    await _dataSource.removeFavorite(movieId);
  }
}