import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'api_exception.dart';

part 'api_client.g.dart';

/// Centralized HTTP client for all backend communication.
///
/// • Auto-selects the correct base URL per platform
/// • Configures sensible timeouts (stream extraction can be slow)
/// • Adds a logging interceptor in debug builds
class ApiClient {
  final Dio _dio;
  final List<String> _baseUrls;

  ApiClient({Dio? dio, List<String>? baseUrls})
    : _dio = dio ?? _createDio(),
      _baseUrls = baseUrls ?? _resolveBaseUrls();

  // ── Factory ──────────────────────────────────────────────────────────

  static Dio _createDio() {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 75),
        responseType: ResponseType.json,
      ),
    );

    if (kDebugMode) {
      dio.interceptors.add(
        LogInterceptor(
          requestBody: false,
          responseBody: true,
          logPrint: (o) => debugPrint('[Dio] $o'),
        ),
      );
    }

    return dio;
  }

  static List<String> _resolveBaseUrls() {
    const configuredUrl = String.fromEnvironment('OCTUNE_API_URL');
    if (configuredUrl.isNotEmpty) return [_normalizeBaseUrl(configuredUrl)];

    if (kIsWeb) return ['http://127.0.0.1:8000'];
    if (defaultTargetPlatform == TargetPlatform.android) {
      return ['http://192.168.100.3:8000', 'http://10.0.2.2:8000'];
    }
    return ['http://127.0.0.1:8000'];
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
    );
  }

  Future<dynamic> post(String path, {Object? data}) async {
    return _requestWithFallback(
      (baseUrl) => _dio.post(_urlFor(baseUrl, path), data: data),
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
    final uri = Uri.parse(_urlFor(_baseUrls.first, path));
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri.toString();
    }
    return uri.replace(queryParameters: queryParameters).toString();
  }

  Future<dynamic> _requestWithFallback(
    Future<Response<dynamic>> Function(String baseUrl) request,
  ) async {
    DioException? lastNetworkError;

    for (var index = 0; index < _baseUrls.length; index++) {
      try {
        final response = await request(_baseUrls[index]);
        return response.data;
      } on DioException catch (e) {
        if (!_shouldTryNextBaseUrl(e) || index == _baseUrls.length - 1) {
          throw _mapDioError(e, attemptedBaseUrls: _baseUrls);
        }
        lastNetworkError = e;
        debugPrint(
          'Backend unavailable at ${_baseUrls[index]}; trying '
          '${_baseUrls[index + 1]}.',
        );
      }
    }

    throw _mapDioError(lastNetworkError!, attemptedBaseUrls: _baseUrls);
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
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiException(
          message:
              'Request timed out. Is the backend running?$attemptedServers',
          originalError: e,
        );
      case DioExceptionType.connectionError:
        return ApiException(
          message:
              'Could not connect to server. Check your connection.'
              '$attemptedServers',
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

  void dispose() {
    _dio.close();
  }
}

// ── Riverpod provider ──────────────────────────────────────────────────

@Riverpod(keepAlive: true)
ApiClient apiClient(Ref ref) {
  final client = ApiClient();
  ref.onDispose(() => client.dispose());
  return client;
}
