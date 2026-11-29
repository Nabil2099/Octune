import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:octune/data/youtube/api_client.dart';
import 'package:octune/data/youtube/api_exception.dart';

class _ScriptedHttpAdapter implements HttpClientAdapter {
  _ScriptedHttpAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options, int callCount)
  _handler;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    calls++;
    return _handler(options, calls);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('defaultApiConnectTimeout allows at least 15 seconds', () {
    expect(defaultApiConnectTimeout, greaterThanOrEqualTo(const Duration(seconds: 15)));
  });

  test('GET retries once on connectionTimeout and succeeds', () async {
    final adapter = _ScriptedHttpAdapter((options, callCount) async {
      if (callCount == 1) {
        throw DioException.connectionTimeout(
          timeout: defaultApiConnectTimeout,
          requestOptions: options,
        );
      }
      return ResponseBody.fromString(
        jsonEncode({'results': []}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });
    final dio = Dio()..httpClientAdapter = adapter;
    final client = ApiClient(
      dio: dio,
      baseUrls: const ['https://octune-api.vercel.app'],
      retryDelay: Duration.zero,
    );

    final data = await client.get('/search', queryParameters: {'q': 'test'});

    expect(adapter.calls, 2);
    expect(data, {'results': []});
  });

  test('POST does not retry on connectionTimeout', () async {
    final adapter = _ScriptedHttpAdapter((options, callCount) async {
      throw DioException.connectionTimeout(
        timeout: defaultApiConnectTimeout,
        requestOptions: options,
      );
    });
    final dio = Dio()..httpClientAdapter = adapter;
    final client = ApiClient(
      dio: dio,
      baseUrls: const ['https://octune-api.vercel.app'],
      retryDelay: Duration.zero,
    );

    await expectLater(
      client.post('/feedback', data: {'id': '1'}),
      throwsA(isA<ApiException>()),
    );
    expect(adapter.calls, 1);
  });
}
