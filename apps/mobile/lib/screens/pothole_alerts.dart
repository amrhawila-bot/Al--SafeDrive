import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../data/location_gate.dart';
import '../data/radar_service.dart';
import '../data/trip_service.dart';
import '../domain/pothole.dart';
import '../domain/radar.dart' show haversineMeters, hazardVoiceAlert;
import '../ui/app_theme.dart';

/// Pothole/bump alerts:
/// 1) Ahead: OSM-mapped hazards, first alert at 2 km. Coverage is
///    sparse — empty means unmapped, never "road clear".
/// 2) After passing: accelerometer jolt detection (Android native
///    stream) reports a possible bump/pothole just passed.
class PotholeAlerts extends StatefulWidget {
  final bool tripRunning;
  const PotholeAlerts({super.key, required this.tripRunning});
  @override
  State<PotholeAlerts> createState() => _PotholeAlertsState();
}

class _PotholeAlertsState extends State<PotholeAlerts> {
  static const _accelChannel = EventChannel('safedrive/accelerometer');
  final _service = RadarService();
  final _detector = BumpDetector();
  StreamSubscription<Position>? _posSub;
  StreamSubscription<dynamic>? _accelSub;
  List<RoadHazard> _hazards = const [];
  NearestHazard? _nearest;
  Position? _position;
  String _status = 'تنبيهات الحفر هتشتغل مع بدء الرحلة.';
  String? _bumpNote;
  int? _alertedId;
  int? _alertedBand;
  DateTime? _lastFetchAt;
  double? _fetchLat, _fetchLon;

  @override
  void initState() {
    super.initState();
    if (widget.tripRunning) _start();
  }

  @override
  void didUpdateWidget(PotholeAlerts old) {
    super.didUpdateWidget(old);
    if (widget.tripRunning && !old.tripRunning) _start();
    if (!widget.tripRunning && old.tripRunning) _stop();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _accelSub?.cancel();
    super.dispose();
  }

  void _stop() {
    _posSub?.cancel();
    _accelSub?.cancel();
    _posSub = null;
    _accelSub = null;
    if (mounted) {
      setState(() => _status = 'تنبيهات الحفر واقفة (الرحلة انتهت).');
    }
  }

  Future<void> _start() async {
    // Accelerometer (Android). Absent elsewhere: say so honestly.
    if (!kIsWeb && Platform.isAndroid) {
      _accelSub = _accelChannel.receiveBroadcastStream().listen(
        (event) {
          if (event is List && event.length >= 3) {
            final speedKmh = _position == null
                ? null
                : (_position!.speed * 3.6).clamp(0, 300).toDouble();
            final bump = _detector.addSample(
              now: DateTime.now(),
              x: (event[0] as num).toDouble(),
              y: (event[1] as num).toDouble(),
              z: (event[2] as num).toDouble(),
              speedKmh: speedKmh,
            );
            if (bump && mounted) {
              setState(() => _bumpNote =
                  '⚠️ عدّيت حفرة أو مطب محتمل دلوقتي (اهتزاز قوي اتسجل) — خليك حذر، وممكن يكون سطح الطريق نفسه.');
              TripService.beep();
              HapticFeedback.heavyImpact();
            }
          }
        },
        onError: (_) {
          if (mounted) {
            setState(() => _bumpNote =
                'حساس التسارع غير متاح على الجهاز ده، فاكتشاف الحفر بعد ما تعديها مش شغال.');
          }
        },
      );
    }
    try {
      // Shared gate with radar alerts (both start with the trip).
      final gate = await LocationGate.ensure();
      if (!gate.ready) {
        if (mounted) {
          setState(() => _status =
              '${gate.message} تنبيهات الحفر اللي قدامك واقفة لحد ما الموقع يشتغل (اكتشاف الاهتزاز لسه شغال).');
        }
        return;
      }
      final cached = await _service.loadCachedHazards();
      if (cached.hazards.isNotEmpty) _hazards = cached.hazards;
      _posSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high, distanceFilter: 25),
      ).listen(_onPosition, onError: (Object e) {
        if (mounted) {
          setState(() => _status =
              'الموقع وقف أثناء تتبع الحفر. اتأكد إن GPS شغال.');
        }
      });
      if (mounted) {
        setState(() => _status =
            'الموقع شغال — مستنيين أول إشارة GPS لتنبيهات الحفر…');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _status =
            'تعذر تشغيل الموقع لتنبيهات الحفر. اتأكد إن GPS والموقع الدقيق شغالين.');
      }
    }
  }

  Future<void> _refresh(Position position) async {
    final moved = _fetchLat == null
        ? double.infinity
        : haversineMeters(
            _fetchLat!, _fetchLon!, position.latitude, position.longitude);
    final stale = _lastFetchAt == null ||
        DateTime.now().difference(_lastFetchAt!) > const Duration(hours: 6);
    if (moved < 5000 && !stale) return;
    HazardFetchResult result;
    try {
      result = await _service.fetchHazardsAround(
          position.latitude, position.longitude);
    } catch (_) {
      result = const HazardFetchResult([],
          error: 'الموقع شغال، لكن تحديث بيانات الحفر فشل — هنحاول تاني تلقائيًا');
    }
    _fetchLat = position.latitude;
    _fetchLon = position.longitude;
    _lastFetchAt = DateTime.now();
    if (result.hazards.isNotEmpty || !result.fromCache) {
      _hazards = result.hazards;
    }
    if (result.error != null && mounted) {
      setState(() => _status = result.error!);
    }
  }

  Future<void> _onPosition(Position position) async {
    _position = position;
    await _refresh(position);
    final nearest =
        nearestHazard(_hazards, position.latitude, position.longitude);
    if (!mounted) return;
    setState(() {
      _nearest = nearest;
      _status = _hazards.isEmpty
          ? 'مفيش حفر أو مطبات مسجلة في OpenStreetMap حوالينك — التغطية ضعيفة جدًا في مصر، فده مش معناه إن الطريق سليم.'
          : 'بنراقب ${_hazards.length} حفرة/مطب مسجل حوالينك، التنبيه بيبدأ من ٢ كم.';
    });
    final band = potholeAlertBand(nearest?.distanceMeters);
    final speedKmh = (position.speed * 3.6).clamp(0, 300);
    final audible = speedKmh >= 15 && position.accuracy <= 60;
    if (band != null && nearest != null && audible) {
      final newBand = _alertedId != nearest.hazard.id ||
          _alertedBand == null ||
          band < _alertedBand!;
      if (newBand) {
        _alertedId = nearest.hazard.id;
        _alertedBand = band;
        await TripService.speak(
            hazardVoiceAlert(nearest.hazard.kind, band));
        await HapticFeedback.heavyImpact();
      }
    }
  }

  String get _nearestText {
    final nearest = _nearest;
    if (nearest == null) return _status;
    final kind = nearest.hazard.kind == 'pothole' ? 'حفرة' : 'مطب';
    final meters = nearest.distanceMeters.round();
    if (potholeAlertBand(nearest.distanceMeters) != null) {
      return '⚠️ $kind مسجلة قدامك على بعد $meters متر — هدّي وخليك حذر.';
    }
    return 'أقرب $kind مسجلة على بعد $meters متر. $_status';
  }

  @override
  Widget build(BuildContext context) {
    final danger =
        potholeAlertBand(_nearest?.distanceMeters) != null && widget.tripRunning;
    return SdCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SdIconBadge(
              icon: Icons.warning_amber_rounded,
              color: danger ? SdColors.danger : SdColors.amber),
          const SizedBox(width: 14),
          const Expanded(
            child: Text('تنبيهات الحفر والمطبات',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ),
        ]),
        const SizedBox(height: 8),
        Text(_nearestText,
            style: TextStyle(
                height: 1.6,
                fontWeight: danger ? FontWeight.w900 : FontWeight.w500,
                color: danger ? SdColors.danger : SdColors.text)),
        if (_bumpNote != null) ...[
          const SizedBox(height: 6),
          Text(_bumpNote!,
              style: const TextStyle(
                  height: 1.6,
                  fontWeight: FontWeight.w800,
                  color: SdColors.amber)),
        ],
        const SizedBox(height: 6),
        const Text(
          'اللي قدامك من OpenStreetMap © المساهمين (ODbL) وتغطيته للحفر ضعيفة وممكن تكون ناقصة أو قديمة. '
          'واللي عديته بيتلقط من اهتزاز الموبايل كاحتمال مش تأكيد. التزم دايمًا بعينك على الطريق.',
          style: TextStyle(color: SdColors.muted, fontSize: 12, height: 1.6),
        ),
      ]),
    );
  }
}
