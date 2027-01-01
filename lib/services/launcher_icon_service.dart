import 'package:flutter/services.dart';

import '../models/app_icon_style.dart';

class LauncherIconService {
  static const MethodChannel _channel = MethodChannel(
    'io.github.octagonalstar.blcuone/launcher_icon',
  );

  static Future<void> apply(AppIconStyle style) async {
    try {
      await _channel.invokeMethod<void>('setIconStyle', {
        'style': style.name,
      });
    } catch (_) {
      // Launcher icon switching is Android-only and non-critical elsewhere.
    }
  }
}
