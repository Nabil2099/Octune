import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_exception.dart';

const _productionBackendUrl = 'https://octune-api.vercel.app';
const defaultApiConnectTimeout = Duration(seconds: 15);
const defaultApiSendTimeout = Duration(seconds: 15);
const defaultApiReceiveTimeout = Duration(seconds: 30);

/// Centralized HTTP client for all backend communication.
///
/// Uses an explicit `OCTUNE_API_URL` override when provided, otherwise uses the
/// production backend for every platform and build mode.
class ApiClient {
  final Dio _dio;
  final List<String> _baseUrls;
  final Duration _retryDelay;
  String? _lastSuccessfulBaseUrl;

  ApiClient({
    Dio? dio,
    List<String>? baseUrls,
    Duration retryDelay = const Duration(milliseconds: 500),
  }) : _dio = dio ?? _createDio(),
       _baseUrls = baseUrls ?? _resolveBaseUrls(),
       _retryDelay = retryDelay;

  // ── Factory ──────────────────────────────────────────────────────────

  static Dio _createDio() {
    final dio = Dio(
      BaseOptions(
        connectTimeout: defaultApiConnectTimeout,
        sendTimeout: kIsWeb ? null : defaultApiSendTimeout,
        receiveTimeout: defaultApiReceiveTimeout,
        responseType: ResponseType.json,
      ),
    );

    return dio;
  }

  static List<String> _resolveBaseUrls() {
    const configuredUrl = String.fromEnvironment('OCTUNE_API_URL');
    if (configuredUrl.isNotEmpty) return [_normalizeBaseUrl(configuredUrl)];

    return [_productionBackendUrl];
  }

  static String _normalizeBaseUrl(String url) {
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  static String _urlFor(String baseUrl, String path) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return '${_normalizeBaseUrl(baseUrl)}$normalizedPath';
  }

  // ── Public API ───────────────────────────────────────────────────────

  /// Performs a GET request and returns the decoded response data.
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    return _requestWithFallback(
      (baseUrl) =>
          _dio.get(_urlFor(baseUrl, path), queryParameters: queryParameters),
      method: 'GET',
      path: path,
    );
  }

  Future<dynamic> post(String path, {Object? data}) async {
    return _requestWithFallback(
      (baseUrl) => _dio.post(_urlFor(baseUrl, path), data: data),
      method: 'POST',
      path: path,
    );
  }

  Future<Map<String, dynamic>> fetchLyrics({
    required String id,
    required String title,
    required String artist,
    String? album,
    int? durationSeconds,
  }) async {
    final data = await get(
      '/lyrics',
      queryParameters: {
        'id': id,
        'title': title,
        'artist': artist,
        if (album != null && album.trim().isNotEmpty) 'album': album,
        if (durationSeconds != null && durationSeconds > 0)
          'duration': durationSeconds,
      },
    );
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return data.cast<String, dynamic>();
    throw const FormatException('Invalid lyrics response');
  }

  String backendUrl(String path, {Map<String, String>? queryParameters}) {
    final baseUrl = _lastSuccessfulBaseUrl ?? _baseUrls.first;
    final uri = Uri.parse(_urlFor(baseUrl, path));
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri.toString();
    }
    return uri.replace(queryParameters: queryParameters).toString();
  }

  Future<dynamic> _requestWithFallback(
    Future<Response<dynamic>> Function(String baseUrl) request, {
    required String method,
    required String path,
  }) async {
    DioException? lastNetworkError;
    final totalWatch = Stopwatch()..start();
    var attempts = 0;
    final maxAttemptsPerBaseUrl = method == 'GET' ? 2 : 1;

    final baseUrls = _orderedBaseUrls();
    for (var index = 0; index < baseUrls.length; index++) {
      final baseUrl = baseUrls[index];
      for (var hostAttempt = 0; hostAttempt < maxAttemptsPerBaseUrl; hostAttempt++) {
        attempts++;
        final attemptWatch = Stopwatch()..start();
        try {
          final response = await request(baseUrl);
          _lastSuccessfulBaseUrl = baseUrl;
          _debugLogRequest(
            method: method,
            path: path,
            baseUrl: baseUrl,
            success: true,
            attempts: attempts,
            attemptMs: attemptWatch.elapsedMilliseconds,
            totalMs: totalWatch.elapsedMilliseconds,
            statusCode: response.statusCode,
          );
          return response.data;
        } on DioException catch (e) {
          final canRetrySameHost =
              _shouldTryNextBaseUrl(e) &&
              hostAttempt + 1 < maxAttemptsPerBaseUrl;
          final shouldFallback =
              _shouldTryNextBaseUrl(e) && index < baseUrls.length - 1;
          _debugLogRequest(
            method: method,
            path: path,
            baseUrl: baseUrl,
            success: false,
            attempts: attempts,
            attemptMs: attemptWatch.elapsedMilliseconds,
            totalMs: totalWatch.elapsedMilliseconds,
            statusCode: e.response?.statusCode,
            error: e.type.name,
            willFallback: canRetrySameHost || shouldFallback,
          );
          if (canRetrySameHost) {
            if (_retryDelay > Duration.zero) {
              await Future<void>.delayed(_retryDelay);
            }
            continue;
          }
          if (!shouldFallback) {
            throw _mapDioError(e, attemptedBaseUrls: baseUrls);
          }
          lastNetworkError = e;
          break;
        }
      }
    }

    throw _mapDioError(lastNetworkError!, attemptedBaseUrls: baseUrls);
  }

  List<String> _orderedBaseUrls() {
    final activeBaseUrl = _lastSuccessfulBaseUrl;
    if (activeBaseUrl == null || !_baseUrls.contains(activeBaseUrl)) {
      return _baseUrls;
    }
    return [
      activeBaseUrl,
      for (final baseUrl in _baseUrls)
        if (baseUrl != activeBaseUrl) baseUrl,
    ];
  }

  void _debugLogRequest({
    required String method,
    required String path,
    required String baseUrl,
    required bool success,
    required int attempts,
    required int attemptMs,
    required int totalMs,
    int? statusCode,
    String? error,
    bool willFallback = false,
  }) {
    if (!kDebugMode) return;
    final status = success ? 'ok' : 'fail';
    final code = statusCode == null ? '' : ' status=$statusCode';
    final failure = error == null ? '' : ' error=$error';
    final fallback = willFallback ? ' fallback=true' : '';
    debugPrint(
      '[ApiClient] $method $path $status base=$baseUrl '
      'attempts=$attempts attempt=${attemptMs}ms total=${totalMs}ms'
      '$code$failure$fallback',
    );
  }

  static bool _shouldTryNextBaseUrl(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.connectionError:
        return true;
      case DioExceptionType.unknown:
        return e.response == null;
      default:
        return false;
    }
  }

  // ── Error mapping ────────────────────────────────────────────────────

  static ApiException _mapDioError(
    DioException e, {
    List<String> attemptedBaseUrls = const [],
  }) {
    final attemptedServers =
        attemptedBaseUrls.isEmpty
            ? ''
            : ' Tried: ${attemptedBaseUrls.join(', ')}.';
    final attemptedLocalBackend = attemptedBaseUrls.any(_isLocalBackendUrl);
    final androidHint =
        attemptedLocalBackend &&
                defaultTargetPlatform == TargetPlatform.android &&
                !kReleaseMode
            ? ' For a physical Android phone, run '
                '`adb reverse tcp:8000 tcp:8000` before launching, or start '
                'with `--dart-define=OCTUNE_API_URL=http://YOUR_LAN_IP:8000`.'
            : '';
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiException(
          message:
              'Request timed out. Is the backend running?$attemptedServers'
              '$androidHint',
          originalError: e,
        );
      case DioExceptionType.connectionError:
        return ApiException(
          message:
              'Could not connect to server. Check your connection.'
              '$attemptedServers$androidHint',
          originalError: e,
        );
      case DioExceptionType.badResponse:
        final statusCode = e.response?.statusCode;
        final detail =
            e.response?.data is Map
                ? e.response?.data['detail'] ?? e.message
                : e.message;
        return ApiException(
          message: detail ?? 'Server error',
          statusCode: statusCode,
          originalError: e,
        );
      default:
        return ApiException(
          message: e.message ?? 'An unexpected network error occurred',
          originalError: e,
        );
    }
  }

  static bool _isLocalBackendUrl(String url) {
    final host = Uri.tryParse(url)?.host;
    return host == '127.0.0.1' ||
        host == 'localhost' ||
        host == '10.0.2.2' ||
        (host?.startsWith('192.168.') ?? false);
  }

  void dispose() {
    _dio.close();
  }
}
