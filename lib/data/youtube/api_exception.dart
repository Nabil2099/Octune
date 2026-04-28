/// Custom exception for API errors, wrapping Dio failures into something
/// the UI layer can display without leaking implementation details.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic originalError;

  const ApiException({
    required this.message,
    this.statusCode,
    this.originalError,
  });

  bool get isTimeout =>
      message.contains('timed out') || message.contains('timeout');

  bool get isConnectionError =>
      message.contains('connection') || statusCode == null;

  @override
  String toString() => 'ApiException($statusCode): $message';
}
