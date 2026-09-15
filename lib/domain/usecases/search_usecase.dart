class SearchUsecase {
  final AuthRepository repository;

  SearchUsecase({required this.repository});

  Future<List<MovieEntity>> call(String query) async {
    return repository.login(query, ''); // TODO: Actually use a different method
  }
}