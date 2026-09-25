import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/auth_repository_interface.dart';

class SearchUsecase {
  final AuthRepository repository;

  SearchUsecase({required this.repository});

  Future<List<MovieEntity>> call(String query) async {
    return repository.searchMovies(query);
  }
}