import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie_app/infra/datasources/recommendation_remote_data_source.dart';

class _RecordingAdapter implements HttpClientAdapter {
  Duration? receiveTimeout;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    receiveTimeout = options.receiveTimeout;
    return ResponseBody.fromString('{"id":1,"title":"Nueva","tmdb_id":2,"favorite":false}', 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('pedir una recomendación espera más que los 60 segundos del backend', () async {
    final adapter = _RecordingAdapter();
    final dio = Dio(BaseOptions(receiveTimeout: const Duration(seconds: 30)))..httpClientAdapter = adapter;

    await RecommendationRemoteDataSourceImpl(dio: dio).getNewRecommendation();

    expect(adapter.receiveTimeout, greaterThan(const Duration(seconds: 60)));
  });
}
