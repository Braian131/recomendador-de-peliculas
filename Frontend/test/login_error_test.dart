import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/infra/datasources/auth_remote_data_source.dart';
import 'package:movie_app/infra/repositories/auth_repository_impl.dart';

class _UnauthorizedAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString('{"error":"credenciales inválidas"}', 401, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

void main() {
  test('el login fallido muestra el mensaje del backend', () async {
    final dio = Dio()..httpClientAdapter = _UnauthorizedAdapter();
    final repository = AuthRepositoryImpl(dataSource: AuthRemoteDataSourceImpl(dio: dio));

    await expectLater(
      repository.login('nadie', 'secreto1'),
      throwsA(isA<AuthFailure>().having((e) => '$e', 'texto', 'credenciales inválidas')),
    );
  });
}
