import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../data/radar_service.dart';
import '../data/trip_service.dart';
import '../domain/radar.dart';
import '../ui/app_theme.dart';

/// Speed-camera (radar) alerts while the app is open, using
/// OpenStreetMap nodes cached on device. Coverage may be incomplete.
class RadarAlerts extends StatefulWidget {
  final ValueChanged<List<SpeedCamera>>? onCamerasChanged;
  // Trip start auto-enables radar: previously the switch defaulted
  // off, so starting a trip alone never produced radar alerts.
  final bool autoEnable;
  const RadarAlerts({super.key, this.onCamerasChanged, this.autoEnable = false});
  @override
  State<RadarAlerts> createState() => _RadarAlertsState();
}

class _RadarAlertsState extends State<RadarAlerts> {
  final _service = RadarService();
  StreamSubscription<Position>? _sub;
  List<SpeedCamera> _cameras = const [];
  NearestCamera? _nearest;
  Position? _position;
  bool _enabled = false;
  bool _busy = false;
  String _status =
      'تنبيهات الرادار واقفة. فعّلها عشان نحذّرك قبل كاميرات السرعة.';
  DateTime? _lastFetchAt;
  double? _fetchLat, _fetchLon;
  String? _fetchError;
  int? _alertedCameraId;
  int? _alertedBand;
  DateTime? _lastBeep;

  @override
  void didUpdateWidget(RadarAlerts old) {
    super.didUpdateWidget(old);
    if (widget.autoEnable && !old.autoEnable && !_enabled && !_busy) {
      _toggle(true);
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _toggle(bool value) async {
    if (!value) {
      await _sub?.cancel();
      _sub = null;
      setState(() {
        _enabled = false;
        _status = 'تنبيهات الرادار واقفة.';
      });
      return;
    }
    setState(() => _busy = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        setState(
            () => _status = 'خدمة الموقع مقفولة على الجهاز — فعّل GPS الأول.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() => _status =
            'إذن الموقع مرفوض، فتنبيهات الرادار مش هتشتغل. فعّله من إعدادات الجهاز.');
        return;
      }
      final cached = await _service.loadCached();
      if (cached.cameras.isNotEmpty) {
        _cameras = cached.cameras;
        widget.onCamerasChanged?.call(_cameras);
      }
      final position = await Geolocator.getCurrentPosition(
          locationSettings:
              const LocationSettings(accuracy: LocationAccuracy.high));
      await _refresh(position, force: true);
      _sub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high, distanceFilter: 25),
      ).listen(_onPosition);
      if (mounted) setState(() => _enabled = true);
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'تعذر تشغيل الموقع دلوقتي. جرّب تاني.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh(Position position, {bool force = false}) async {
    final moved = _fetchLat == null
        ? double.infinity
        : haversineMeters(
            _fetchLat!, _fetchLon!, position.latitude, position.longitude);
    final stale = _lastFetchAt == null ||
        DateTime.now().difference(_lastFetchAt!) > const Duration(hours: 6);
    if (!force && moved < 5000 && !stale) return;
    final result =
        await _service.fetchAround(position.latitude, position.longitude);
    _fetchLat = position.latitude;
    _fetchLon = position.longitude;
    _lastFetchAt = DateTime.now();
    if (result.cameras.isNotEmpty || !result.fromCache) {
      _cameras = result.cameras;
      widget.onCamerasChanged?.call(_cameras);
      await TripService.updateCameras(_cameras);
    }
    _fetchError = result.error;
  }

  Future<void> _onPosition(Position position) async {
    _position = position;
    await _refresh(position);
    final nearest =
        nearestCamera(_cameras, position.latitude, position.longitude);
    if (!mounted) return;
    setState(() {
      _nearest = nearest;
      _status = _fetchError ??
          (_cameras.isEmpty
              ? 'مفيش كاميرات سرعة مسجلة في OpenStreetMap حوالين موقعك دلوقتي — التغطية ممكن تكون ناقصة.'
              : 'بنراقب ${_cameras.length} كاميرا سرعة حوالينك من OpenStreetMap.');
    });
    final band = radarAlertBand(nearest?.distanceMeters);
    if (band != null && nearest != null) {
      final now = DateTime.now();
      final newBand = _alertedCameraId != nearest.camera.id ||
          _alertedBand == null ||
          band < _alertedBand!;
      if (newBand ||
          _lastBeep == null ||
          now.difference(_lastBeep!) > const Duration(seconds: 45)) {
        _alertedCameraId = nearest.camera.id;
        _alertedBand = band;
        _lastBeep = now;
        await TripService.beep();
        await HapticFeedback.heavyImpact();
      }
    }
  }

  String get _nearestText {
    final nearest = _nearest;
    if (!_enabled) return _status;
    if (nearest == null) return _status;
    final meters = nearest.distanceMeters.round();
    final speed = nearest.camera.maxspeed;
    final warning = radarWarning(nearest.distanceMeters);
    final prefix = switch (warning) {
      RadarWarning.imminent => '⚠️ رادار قريب جدًا — هدّي دلوقتي!',
      RadarWarning.approaching =>
        'انتبه: رادار قدامك (التنبيه بيبدأ من ١٫٥ كم وبيتكرر وانت بتقرّب)',
      RadarWarning.none => 'أقرب رادار مسجل',
    };
    return '$prefix على بعد $meters متر'
        '${speed == null ? '' : ' — السرعة المسجلة $speed'}'
        '${_position == null ? '' : ' · سرعتك ${(_position!.speed * 3.6).clamp(0, 300).round()} كم/س · دقة GPS ±${_position!.accuracy.round()} متر'}';
  }

  @override
  Widget build(BuildContext context) {
    final warning = radarWarning(_nearest?.distanceMeters);
    final danger = _enabled && warning != RadarWarning.none;
    return SdCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SdIconBadge(
              icon: Icons.radar_rounded,
              color: danger ? SdColors.danger : SdColors.amber),
          const SizedBox(width: 14),
          const Expanded(
            child: Text('تنبيهات الرادار وكاميرات السرعة',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ),
          Switch(value: _enabled, onChanged: _busy ? null : _toggle),
        ]),
        const SizedBox(height: 8),
        Text(_busy ? 'بنجهّز الموقع وبيانات الرادار…' : _nearestText,
            style: TextStyle(
                height: 1.6,
                fontWeight: danger ? FontWeight.w900 : FontWeight.w500,
                color: danger ? SdColors.danger : SdColors.text)),
        const SizedBox(height: 6),
        const Text(
          'البيانات من OpenStreetMap © المساهمين (ODbL) وبتتحفظ على جهازك للعمل دون اتصال. '
          'التغطية مجتمعية وممكن تكون ناقصة أو قديمة، ودقة GPS ممكن تقدّم أو تأخّر التنبيه بعشرات الأمتار — التزم دايمًا بلافتات الطريق وحد السرعة.',
          style: TextStyle(color: SdColors.muted, fontSize: 12, height: 1.6),
        ),
      ]),
    );
  }
}
