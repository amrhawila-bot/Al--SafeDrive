/// Pure-Dart platform capability guards (no Flutter imports).
///
/// Windows/macOS/Linux desktop: camera-first prototype. There is no
/// Health Connect / HealthKit on desktop, so wearable health data is
/// honestly unavailable there — never fabricated, never mocked as real.
enum AppPlatform { android, ios, windows, macos, linux, web, unknown }

class PlatformSupport {
  final AppPlatform platform;
  const PlatformSupport(this.platform);

  bool get isDesktop =>
      platform == AppPlatform.windows ||
      platform == AppPlatform.macos ||
      platform == AppPlatform.linux;

  bool get isMobile =>
      platform == AppPlatform.android || platform == AppPlatform.ios;

  /// Health Connect (Android) / HealthKit (iOS) only.
  bool get healthBridgeSupported => isMobile;

  /// Webcam / phone camera expected; actual availability is checked
  /// at runtime and absence is shown explicitly.
  bool get cameraExpected => platform != AppPlatform.unknown;

  String get platformName => platform.name;

  String? get healthUnavailableReason => healthBridgeSupported
      ? null
      : 'Wearable health data is unavailable on $platformName: '
          'Health Connect / HealthKit exist only on Android / iOS. '
          'Camera monitoring still works without a watch.';

  /// Wide-window layout breakpoint (desktop window / tablet).
  static const double wideBreakpoint = 900;
  static bool isWideLayout(double width) => width >= wideBreakpoint;
}
