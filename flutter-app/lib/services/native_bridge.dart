import 'dart:async';
import 'package:flutter/services.dart';

class NativeBridge {
  static const MethodChannel _ch = MethodChannel('com.elysion.native/bridge');
  static const EventChannel _tiltCh = EventChannel('com.elysion.native/tilt');

  static Stream<List<double>>? _tiltStream;

  static void listenNativeActions(void Function(String action) onAction) {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'onNativeAction' && call.arguments is String) {
        onAction(call.arguments as String);
      }
    });
  }

  static Future<String?> getInitialAction() async {
    try {
      return await _ch.invokeMethod<String>('getInitialAction');
    } catch (_) {
      return null;
    }
  }

  static Future<void> updateWidget({
    required String title,
    required String artist,
    required bool isPlaying,
    String coverUrl = '',
  }) async {
    try {
      await _ch.invokeMethod('updateWidget', {
        'title': title,
        'artist': artist,
        'isPlaying': isPlaying,
        'coverUrl': coverUrl,
      });
    } catch (_) {}
  }

  static Future<void> setKeepScreenOn(bool on) async {
    try {
      await _ch.invokeMethod('setKeepScreenOn', {'on': on});
    } catch (_) {}
  }

  static Future<String?> pickImageBase64() async {
    try {
      return await _ch.invokeMethod<String>('pickImageBase64');
    } catch (_) {
      return null;
    }
  }

  static Stream<List<double>> get tiltStream {
    _tiltStream ??= _tiltCh.receiveBroadcastStream().map((event) {
      if (event is List && event.length >= 2) {
        return [(event[0] as num).toDouble(), (event[1] as num).toDouble()];
      }
      return <double>[0.0, 0.0];
    }).handleError((_) {});
    return _tiltStream!;
  }
}
