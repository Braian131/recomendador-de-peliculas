abstract class AppException implements Exception {
  final String message;
  final dynamic error;

  AppException(this.message, [this.error]);

  @override
  String toString() => 'AppException: $message';
}

class ServerException extends AppException {
  ServerException(super.message, [super.error]);
}

class CacheException extends AppException {
  CacheException(super.message, [super.error]);
}