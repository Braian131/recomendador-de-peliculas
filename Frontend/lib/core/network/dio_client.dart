import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/errors/app_error.dart';

typedef TokenGetter = String? Function();

/// Se llama cuando la API rechaza el token de la sesión actual.
void Function()? onSessionExpired;

Dio createDioClient({TokenGetter? tokenGetter}) {
  final dio = Dio(BaseOptions(
    baseUrl: ApiConstants.baseUrl,
    connectTimeout: const Duration(seconds: 30),
    receiveTimeout: const Duration(seconds: 30),
    sendTimeout: const Duration(seconds: 30),
  ));

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final token = tokenGetter?.call();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (DioException error, ErrorInterceptorHandler handler) {
        final token = tokenGetter?.call() ?? '';
        // Si el token ya cambió, la respuesta es de una sesión anterior
        if (error.response?.statusCode == 401 &&
            token.isNotEmpty &&
            error.requestOptions.headers['Authorization'] == 'Bearer $token') {
          onSessionExpired?.call();
        }
        handler.next(error);
      },
    ),
  );

  return dio;
}

/// Usa el mensaje de la API; si no hay, uno que se entienda en pantalla.
Exception mapDioException(DioException e) {
  final statusCode = e.response?.statusCode;
  final data = e.response?.data;
  final message = data is Map ? data['message'] ?? data['error'] : null;

  if (statusCode == 401) return AuthException('${message ?? 'la sesión no es válida'}');
  if (e.response != null) {
    return ServerException('${message ?? 'el servidor respondió con un error ($statusCode)'}', e, statusCode);
  }
  return switch (e.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.sendTimeout =>
      NetworkException('el servidor tardó demasiado en responder', e),
    _ => NetworkException('no se pudo conectar con el servidor', e),
  };
}