import 'package:movie_app/domain/entities/user_entity.dart';
import 'package:movie_app/domain/repositories/auth_repository_interface.dart';

class RegisterUsecase {
  final AuthRepository repository;

  RegisterUsecase({required this.repository});

  Future<UserEntity> call(String username, String password) async {
    return repository.register(username, password);
  }
}