import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:device_preview/device_preview.dart';
import 'app.dart';
import 'core/diagnostics/crash_reporter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const crashReporter = CrashReporter(
    dsn: String.fromEnvironment('OCTUNE_CRASH_DSN'),
  );
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    crashReporter.recordFlutterError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    crashReporter.recordError(error, stack, fatal: true);
    return false;
  };

  runZonedGuarded(
    () {
      runApp(
        ProviderScope(
          overrides: [crashReporterProvider.overrideWithValue(crashReporter)],
          child: DevicePreview(
            enabled: kDebugMode && kIsWeb,
            builder: (context) => const OctuneApp(),
          ),
        ),
      );
    },
    (error, stack) {
      crashReporter.recordError(error, stack, fatal: true);
    },
  );
}
