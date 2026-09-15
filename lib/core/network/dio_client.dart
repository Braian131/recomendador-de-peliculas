import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

final Dio dio = Dio(BaseOptions(
  baseUrl: ApiConstants.baseUrl,
  connectTimeout: const Duration(seconds: 30),
  receiveTimeout: const Duration(seconds: 30),
  sendTimeout: const Duration(seconds: 30),
));

dio.interceptors.add(
  InterceptorsWrapper(
    onError: (DioException error, ErrorInterceptorHandler handler) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          handler.next(AppException('Tiempo de conexión agotado', error));
          return;
        case DioExceptionType.connectionError:
          handler.next(AppException('Error de conexión', error));
          return;
        case DioExceptionType.badResponse:
          handler.next(AppException(
            'Error del servidor: ${error.response?.statusCode}',
            error,
          ));
          return;
        case DioExceptionType.cancel:
          handler.next(AppException('Solicitud cancelada', error));
          return;
        default:
          handler.next(AppException('Error inesperado', error));
          return;
      }
    },
    onResponse: (Response<dynamic> response, ResponseInterceptorHandler handler) {
      handler.next(response);
    },
  ),
);

final PrettyDioLogger logger = PrettyDioLogger(
  request: true,
  requestBody: true,
  responseBody: true,
  error: true,
  compact: true,
  maxWidth: 90,
);