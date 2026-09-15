class LoginUsecase {
  final AuthRepository repository;

  LoginUsecase({required this.repository});

  Future<UserEntity> call(String username, String password) async {
    return repository.login(username, password);
  }
}