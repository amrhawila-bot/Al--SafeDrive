import 'package:geolocator/geolocator.dart';

enum LocationGateState {
  ready,
  serviceDisabled,
  denied,
  deniedForever,
  unableToDetermine,
  error,
}

class LocationGateResult {
  final LocationGateState state;
  final String message;
  const LocationGateResult(this.state, this.message);
  bool get ready => state == LocationGateState.ready;
}

/// One shared location-permission flow for the whole app.
///
/// Radar and pothole alerts both start when a trip starts. If each
/// widget requested the Android permission at the same moment, the
/// second request could fail with a generic platform error (seen on
/// device as "تعذر تشغيل الموقع دلوقتي"). All callers now await the
/// same in-flight request and get a specific, honest diagnostic.
class LocationGate {
  static Future<LocationGateResult>? _inFlight;

  static Future<LocationGateResult> ensure() {
    return _inFlight ??= _ensure().whenComplete(() => _inFlight = null);
  }

  static Future<LocationGateResult> _ensure() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationGateResult(
          LocationGateState.serviceDisabled,
          'خدمة الموقع (GPS) مقفولة على الموبايل. فعّلها من الإعدادات وبعدين دوس إعادة المحاولة.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return switch (permission) {
        LocationPermission.always || LocationPermission.whileInUse =>
          const LocationGateResult(LocationGateState.ready, 'الموقع جاهز.'),
        LocationPermission.denied => const LocationGateResult(
            LocationGateState.denied,
            'إذن الموقع مرفوض. دوس إعادة المحاولة واختار «أثناء استخدام التطبيق» و«دقيق».',
          ),
        LocationPermission.deniedForever => const LocationGateResult(
            LocationGateState.deniedForever,
            'إذن الموقع مرفوض نهائيًا للتطبيق. افتح إعدادات التطبيق وفعّل الموقع «دقيق / أثناء الاستخدام».',
          ),
        LocationPermission.unableToDetermine => const LocationGateResult(
            LocationGateState.unableToDetermine,
            'مش قادرين نحدد حالة إذن الموقع دلوقتي. جرّب إعادة المحاولة.',
          ),
      };
    } catch (e) {
      return LocationGateResult(
        LocationGateState.error,
        'حصل خطأ أثناء تشغيل الموقع (${e.runtimeType}). جرّب إعادة المحاولة، ولو استمر افتح إعدادات التطبيق واتأكد إن الموقع مسموح.',
      );
    }
  }
}
