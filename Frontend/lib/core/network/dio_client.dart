import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';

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
      onResponse: (Response<dynamic> response, ResponseInterceptorHandler handler) {
        handler.next(response);
      },
    ),
  );

  return dio;
}