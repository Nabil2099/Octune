import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _crashDsn = String.fromEnvironment('OCTUNE_CRASH_DSN');

final crashReporterProvider = Provider<CrashReporter>((ref) {
  return CrashReporter(dsn: _crashDsn);
});

class CrashReporter {
  const CrashReporter({required this.dsn});

  final String dsn;

  bool get isRemoteEnabled => dsn.trim().isNotEmpty;

  void recordFlutterError(FlutterErrorDetails details) {
    recordError(
      details.exception,
      details.stack,
      reason: details.context?.toDescription(),
      fatal: false,
    );
  }

  void recordError(
    Object error,
    StackTrace? stackTrace, {
    String? reason,
    bool fatal = false,
  }) {
    if (kDebugMode || !isRemoteEnabled) {
      debugPrint(
        '[CrashReporter] ${fatal ? 'fatal' : 'error'}'
        '${reason == null ? '' : ' reason=$reason'} error=$error',
      );
      if (stackTrace != null) debugPrint('$stackTrace');
      return;
    }

    // Remote crash SDK wiring belongs here once a release DSN/provider is chosen.
    debugPrint('[CrashReporter] remote crash reporting configured');
  }
}
