import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

typedef TokenGetter = String? Function();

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
        if (error.response?.statusCode == 401) {
          // Token expired or invalid - will be handled by router refresh
        }
        handler.next(error);
      },
      onResponse: (Response<dynamic> response, ResponseInterceptorHandler handler) {
        handler.next(response);
      },
    ),
  );

  dio.interceptors.add(
    PrettyDioLogger(
      request: true,
      requestBody: true,
      responseBody: true,
      error: true,
      compact: true,
      maxWidth: 90,
    ),
  );

  return dio;
}