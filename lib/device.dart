import 'dart:io';

import 'package:flutter/services.dart';

/// What kind of device the app runs on.
class Device {
  /// True on Fire TV / Android TV. Can be forced for testing with
  /// `--dart-define=FORCE_TV=true`.
  static bool isTv = const bool.fromEnvironment('FORCE_TV');

  static Future<void> init() async {
    if (isTv || !Platform.isAndroid) return;
    try {
      isTv = await const MethodChannel('iptv_player/device').invokeMethod<bool>('isTv') ?? false;
    } catch (_) {}
  }
}
