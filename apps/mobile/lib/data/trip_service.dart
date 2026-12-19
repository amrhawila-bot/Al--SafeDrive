import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../domain/radar.dart';

/// Android foreground service for an active trip. It keeps a visible
/// notification and (when cameras are supplied) checks location
/// against cached speed cameras in the background.
///
/// Honest platform limit: Android restricts background camera use and
/// Flutter's camera/ML Kit stream is tied to the visible activity, so
/// face monitoring is NOT guaranteed with the screen off or the app
/// minimized. Radar/location alerts are the background-capable part.
class TripService {
  static const _channel = MethodChannel('safedrive/trip_service');
  static const _alertChannel = MethodChannel('safedrive/alert');

  static bool get _android => !kIsWeb && Platform.isAndroid;

  static Future<bool> start({List<SpeedCamera> cameras = const []}) async {
    if (!_android) return false;
    await Permission.notification.request();
    try {
      return await _channel.invokeMethod<bool>('start', {
            'camerasJson': jsonEncode(cameras.map((c) => c.toJson()).toList()),
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> updateCameras(List<SpeedCamera> cameras) async {
    if (!_android) return;
    try {
      await _channel.invokeMethod('updateCameras', {
        'camerasJson': jsonEncode(cameras.map((c) => c.toJson()).toList()),
      });
    } catch (_) {}
  }

  static Future<void> stop() async {
    if (!_android) return;
    try {
      await _channel.invokeMethod('stop');
    } catch (_) {}
  }

  /// THE one alert sound: user's custom file if chosen, else the
  /// single default loud tone on the alarm stream (Android).
  static Future<void> beep() async {
    if (_android) {
      try {
        await _alertChannel.invokeMethod('beep');
        return;
      } catch (_) {}
    }
    await SystemSound.play(SystemSoundType.alert);
  }
/// Custom alert sound (Android): pick from phone files, persisted
  /// in app storage; preview/test; reset to the default tone.
  static Future<String?> pickCustomSound() async {
    if (!_android) return null;
    try {
      return await _alertChannel.invokeMethod<String>('pickSound');
    } catch (_) {
      return null;
    }
  }

  static Future<String?> customSoundName() async {
    if (!_android) return null;
    try {
      return await _alertChannel.invokeMethod<String>('soundState');
    } catch (_) {
      return null;
    }
  }

  static Future<void> testSound() async {
    if (_android) {
      try {
        await _alertChannel.invokeMethod('testSound');
        return;
      } catch (_) {}
    }
    await SystemSound.play(SystemSoundType.alert);
  }

  /// Arabic voice alert (loud, alarm stream) after the one alert
  /// tone. Native side drops overlaps so phrases never stack.
  static Future<void> speak(String text, {bool urgent = false}) async {
    if (!_android) return;
    try {
      await _alertChannel
          .invokeMethod('speak', {'text': text, 'urgent': urgent});
    } catch (_) {}
  }

  /// Visible PiP window keeps camera monitoring on screen when
  /// leaving the app; Android does not guarantee hidden camera.
  static Future<bool> enterPictureInPicture() async {
    if (!_android) return false;
    try {
      return await _channel.invokeMethod<bool>('enterPip') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setTripActiveForPip(bool active) async {
    if (!_android) return;
    try {
      await _channel.invokeMethod('setTripActive', {'active': active});
    } catch (_) {}
  }

  static Future<void> resetSound() async {
    if (!_android) return;
    try {
      await _alertChannel.invokeMethod('resetSound');
    } catch (_) {}
  }
}
