import 'dart:async';

import 'package:device_preview/device_preview.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';

import 'app.dart';
import 'app_dependencies.dart';
import 'core/diagnostics/crash_reporter.dart';
import 'data/local/database/app_database.dart';

void main() {
  const crashReporter = CrashReporter(
    dsn: String.fromEnvironment('OCTUNE_CRASH_DSN'),
  );
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.linux) {
        JustAudioMediaKit.ensureInitialized(
          linux: true,
          windows: false,
          android: false,
          iOS: false,
          macOS: false,
        );
      }
      FlutterError.onError = (details) {
        FlutterError.presentError(details);
        crashReporter.recordFlutterError(details);
      };
      PlatformDispatcher.instance.onError = (error, stack) {
        crashReporter.recordError(error, stack, fatal: true);
        return false;
      };

      final database = await AppDatabase.getInstance();
      runApp(
        AppDependencies(
          database: database,
          crashReporter: crashReporter,
          child: DevicePreview(
            enabled: isDevicePreviewEnabled,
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
