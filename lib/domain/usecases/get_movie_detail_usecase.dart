import 'package:movie_app/domain/entities/movie_detail_entity.dart';
import 'package:movie_app/domain/repositories/movie_detail_repository_interface.dart';

class GetMovieDetailUsecase {
  final MovieDetailRepository _repository;

  GetMovieDetailUsecase({required MovieDetailRepository repository})
      : _repository = repository;

  Future<MovieDetailEntity> call(int movieId) {
    return _repository.getMovieDetail(movieId);
  }
}