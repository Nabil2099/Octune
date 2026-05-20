import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:device_preview/device_preview.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class OctuneApp extends ConsumerWidget {
  const OctuneApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Octune',
      theme: buildAppTheme(),
      themeMode: ThemeMode.dark,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      locale: kDebugMode && kIsWeb ? DevicePreview.locale(context) : null,
      builder: kDebugMode && kIsWeb ? DevicePreview.appBuilder : null,
    );
  }
}
