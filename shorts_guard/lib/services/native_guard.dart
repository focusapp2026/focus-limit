import 'dart:async';

import 'package:flutter/services.dart';

class NativeGuard {
  NativeGuard._();

  static const _channel = MethodChannel('pym/native_guard');

  static const stateStream = EventChannel('pym/native_guard_state');

  static Future<bool> isAccessibilityEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('isAccessibilityEnabled') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> openPlatform(String packageName) async {
    try {
      return await _channel.invokeMethod<bool>(
            'openPlatform',
            {'packageName': packageName},
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod<void>('openAccessibilitySettings');
    } on PlatformException {
      // The settings screen may be missing on some devices.
    } on MissingPluginException {
      // Native Android channels are unavailable on other platforms.
    }
  }

  static StreamSubscription<dynamic> onUsageChanged(
    Future<void> Function(Map<String, dynamic> snapshot) handler,
  ) {
    return stateStream.receiveBroadcastStream().listen((event) {
      if (event is Map) {
        handler(Map<String, dynamic>.from(event));
      }
    });
  }
}
