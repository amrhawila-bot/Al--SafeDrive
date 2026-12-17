import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

import '../domain/platform_support.dart';

/// Runtime platform detection. Kept out of domain/ so domain stays
/// pure Dart and unit-testable with explicit [AppPlatform] values.
AppPlatform currentAppPlatform() {
  if (kIsWeb) return AppPlatform.web;
  if (Platform.isAndroid) return AppPlatform.android;
  if (Platform.isIOS) return AppPlatform.ios;
  if (Platform.isWindows) return AppPlatform.windows;
  if (Platform.isMacOS) return AppPlatform.macos;
  if (Platform.isLinux) return AppPlatform.linux;
  return AppPlatform.unknown;
}

PlatformSupport currentPlatformSupport() =>
    PlatformSupport(currentAppPlatform());
