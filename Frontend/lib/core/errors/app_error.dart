abstract class AppException implements Exception {
  final String message;
  final dynamic error;

  AppException(this.message, [this.error]);

  @override
  String toString() => message;
}

class ServerException extends AppException {
  final int? statusCode;
  ServerException(super.message, [super.error, this.statusCode]);
}

class CacheException extends AppException {
  CacheException(super.message, [super.error]);
}

class NetworkException extends AppException {
  NetworkException(super.message, [super.error]);
}

class AuthException extends AppException {
  AuthException(super.message, [super.error]);
}

abstract class Failure {
  final String message;
  const Failure(this.message);

  @override
  String toString() => message;
}

class ServerFailure extends Failure {
  final int? statusCode;
  const ServerFailure(super.message, [this.statusCode]);
}

class CacheFailure extends Failure {
  const CacheFailure(super.message);
}

class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

class UnknownFailure extends Failure {
  const UnknownFailure(super.message);
}

Failure mapExceptionToFailure(Exception exception) {
  if (exception is ServerException) {
    return ServerFailure(exception.message, exception.statusCode);
  } else if (exception is CacheException) {
    return CacheFailure(exception.message);
  } else if (exception is NetworkException) {
    return NetworkFailure(exception.message);
  } else if (exception is AuthException) {
    return AuthFailure(exception.message);
  } else {
    return UnknownFailure(exception.toString());
  }
}