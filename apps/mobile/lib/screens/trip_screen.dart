import 'dart:async';

import 'package:flutter/material.dart';
import '../data/local_store.dart';
import '../data/trip_service.dart';
import '../domain/radar.dart';
import '../domain/seatbelt_reminder.dart';
import '../domain/vehicle_profile.dart';
import '../ui/app_theme.dart';
import 'driver_monitor.dart';
import 'pothole_alerts.dart';
import 'radar_alerts.dart';

const _vehicleNames = {
  VehicleType.passengerCar: 'سيارة ملاكي',
  VehicleType.motorcycle: 'موتوسيكل',
  VehicleType.busMinibus: 'أتوبيس / ميكروباص',
  VehicleType.truck: 'شاحنة',
};
const _vehicleIcons = {
  VehicleType.passengerCar: Icons.directions_car_rounded,
  VehicleType.motorcycle: Icons.two_wheeler_rounded,
  VehicleType.busMinibus: Icons.directions_bus_rounded,
  VehicleType.truck: Icons.local_shipping_rounded,
};
const _signalNames = {
  'camera_face': 'وجه السائق بالكاميرا',
  'wearable_context': 'سياق الساعة الذكية',
  'motion': 'حساسات الحركة',
};
const _limitNames = {
  'lighting': 'الإضاءة الضعيفة',
  'glasses': 'النظارات',
  'occlusion': 'حجب الوجه',
  'helmet hides face': 'الخوذة تخفي الوجه',
  'vibration': 'الاهتزاز',
  'camera angle': 'زاوية الكاميرا',
  'passenger occlusion': 'حجب الركاب للرؤية',
  'cab height': 'ارتفاع الكابينة',
  'night driving': 'القيادة الليلية',
};

class TripScreen extends StatefulWidget {
  const TripScreen({super.key});
  @override
  State<TripScreen> createState() => _TripScreenState();
}

class _TripScreenState extends State<TripScreen> {
  final _store = LocalStore();
  VehicleProfile _profile = vehicleProfiles.first;
  int? _tripId;
  bool _busy = false;
  String? _note;
  List<SpeedCamera> _cameras = const [];
  final _seatbelt = SeatbeltReminder();
  Timer? _seatbeltTimer;
  bool _seatbeltAlert = false;
  String? _customSound;
  bool get _running => _tripId != null;

  @override
  void initState() {
    super.initState();
    TripService.customSoundName().then((name) {
      if (mounted) setState(() => _customSound = name);
    });
  }

  @override
  void dispose() {
    _seatbeltTimer?.cancel();
    super.dispose();
  }

  void _checkSeatbelt() {
    if (_seatbelt.reminderDue(DateTime.now())) {
      TripService.beep();
      if (mounted) setState(() => _seatbeltAlert = true);
    }
  }

  Future<void> _toggle() async {
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      if (_running) {
        _seatbeltTimer?.cancel();
        _seatbelt.tripEnded();
        _seatbeltAlert = false;
        await TripService.stop();
        await TripService.setTripActiveForPip(false);
        await _store.endTrip(_tripId!);
        if (mounted) {
          setState(() {
            _tripId = null;
            _note = 'انتهت الرحلة واتحفظت في تقاريرك.';
          });
        }
      } else {
        final id = await _store.startTrip(_profile.type.name);
        _seatbelt.tripStarted(DateTime.now());
        _checkSeatbelt();
        _seatbeltTimer = Timer.periodic(
            const Duration(seconds: 30), (_) => _checkSeatbelt());
        // Foreground service: visible notification + background
        // radar/location alerts as far as Android allows.
        await TripService.start(cameras: _cameras);
        await TripService.setTripActiveForPip(true);
        if (mounted) {
          setState(() {
            _tripId = id;
            _note =
                'الرحلة شغالة: مراقبة النعاس بالكاميرا، وتنبيهات الرادار من ١٫٥ كم، وخدمة أمامية بإشعار ثابت.';
          });
        }
      }
    } catch (_) {
      // Honest fallback: never pretend a trip was saved.
      if (mounted) {
        setState(() => _note = 'تعذر حفظ الرحلة على هذا الجهاز.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => SdScaffold(
        title: 'رحلتي',
        // Sticky, always-visible trip action: the end-trip button used
        // to sit at the very bottom of a long scrolling list, so during
        // a trip the driver could not see how to end it.
        bottomBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: FilledButton.icon(
              key: const Key('trip-toggle-button'),
              onPressed: _busy ? null : _toggle,
              style: FilledButton.styleFrom(
                backgroundColor:
                    _running ? SdColors.danger : SdColors.teal,
                foregroundColor:
                    _running ? Colors.white : const Color(0xFF04211D),
                minimumSize: const Size.fromHeight(60),
              ),
              icon: Icon(
                  _running ? Icons.stop_rounded : Icons.play_arrow_rounded),
              label: Text(_busy
                  ? 'جارٍ الحفظ…'
                  : _running
                      ? 'إنهاء الرحلة'
                      : 'بدء الرحلة'),
            ),
          ),
        ),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            children: [
          SdEntrance(
              child: SdCard(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                Row(children: [
                  SdIconBadge(icon: _vehicleIcons[_profile.type]!),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(_running ? 'رحلة جارية الآن' : 'جاهز للانطلاق؟',
                            style: Theme.of(context).textTheme.titleLarge),
                        Text(_running
                            ? 'بنرافقك بتنبيهات استشارية فقط.'
                            : 'اختر نوع مركبتك عشان نضبط الإشارات والحدود.'),
                      ])),
                  if (_running)
                    const Icon(Icons.circle,
                        size: 12, color: Color(0xFF34D399)),
                ]),
              ]))),
          if (_running) ...[
            const SizedBox(height: 18),
            const DriverMonitor(),
          ],
          const SizedBox(height: 18),
          RadarAlerts(
              autoEnable: _running,
              onCamerasChanged: (cameras) => _cameras = cameras),
          const SizedBox(height: 12),
          PotholeAlerts(tripRunning: _running),
          const SizedBox(height: 12),
          const SdCard(
              child: Row(children: [
            Icon(Icons.info_rounded, color: SdColors.cyan),
            SizedBox(width: 10),
            Expanded(
                child: Text(
              'الخلفية بصراحة: أثناء الرحلة فيه خدمة أمامية بإشعار ثابت بتتابع الموقع وتنبّهك للرادار من ١٫٥ كم حتى لو خرجت من التطبيق. '
              'لكن أندرويد بيقيّد الكاميرا في الخلفية، فمراقبة الوجه والعين مضمونة والتطبيق مفتوح والشاشة شغالة بس — خلّي الموبايل مثبت قدامك.',
              style: TextStyle(height: 1.6),
            )),
          ])),
          const SizedBox(height: 18),
          SdCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Row(children: [
                  SdIconBadge(
                      icon: Icons.airline_seat_recline_normal_rounded,
                      color: _seatbelt.confirmed
                          ? SdColors.teal
                          : SdColors.amber),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text('حزام الأمان',
                        style: TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 16)),
                  ),
                ]),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _seatbelt.confirmed,
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _seatbelt.confirm();
                      _seatbeltAlert = false;
                    } else {
                      _seatbelt.unconfirm();
                    }
                  }),
                  title: const Text('لبست حزام الأمان أنا واللي معايا'),
                  subtitle: const Text(
                      'مفيش حساس حزام في الموبايل، فده تأكيد منك انت. لو بدأت الرحلة من غير تأكيد هنفكّرك كل دقيقتين.'),
                ),
                if (_running && _seatbeltAlert && !_seatbelt.confirmed)
                  const Text('⚠️ اربط حزام الأمان دلوقتي قبل ما تكمل سواقة!',
                      style: TextStyle(
                          color: SdColors.danger,
                          fontWeight: FontWeight.w900,
                          height: 1.6)),
              ])),
          const SizedBox(height: 18),
          SdCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                const Row(children: [
                  SdIconBadge(
                      icon: Icons.volume_up_rounded, color: SdColors.amber),
                  SizedBox(width: 14),
                  Expanded(
                    child: Text('نغمة التنبيه',
                        style: TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 16)),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(
                  _customSound == null
                      ? 'النغمة الافتراضية: نغمة واحدة عالية وواضحة لكل التنبيهات.'
                      : 'النغمة المخصصة: $_customSound (لكل التنبيهات)',
                  style: const TextStyle(height: 1.6),
                ),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      final name = await TripService.pickCustomSound();
                      if (name != null && mounted) {
                        setState(() => _customSound = name);
                        await TripService.testSound();
                      }
                    },
                    icon: const Icon(Icons.library_music_rounded),
                    label: const Text('اختيار من ملفات الموبايل'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => TripService.testSound(),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('تجربة النغمة'),
                  ),
                  if (_customSound != null)
                    OutlinedButton.icon(
                      onPressed: () async {
                        await TripService.resetSound();
                        if (mounted) setState(() => _customSound = null);
                      },
                      icon: const Icon(Icons.restart_alt_rounded),
                      label: const Text('رجوع للافتراضية'),
                    ),
                ]),
              ])),
          const SizedBox(height: 18),
          Text('نوع المركبة', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final p in vehicleProfiles)
              ChoiceChip(
                avatar: Icon(_vehicleIcons[p.type],
                    size: 19,
                    color: p == _profile ? SdColors.bg : SdColors.teal),
                label: Text(_vehicleNames[p.type]!),
                selected: p == _profile,
                selectedColor: SdColors.teal,
                backgroundColor: SdColors.surface,
                labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: p == _profile ? SdColors.bg : SdColors.text),
                side: BorderSide(color: Colors.white.withOpacity(.12)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                onSelected:
                    _running ? null : (_) => setState(() => _profile = p),
              ),
          ]),
          const SizedBox(height: 18),
          SdEntrance(
              index: 1,
              child: SdCard(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    const Text('الإشارات المدعومة',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final s in _profile.supportedSignals)
                        Chip(
                            avatar: const Icon(Icons.check_rounded,
                                size: 16, color: SdColors.teal),
                            label: Text(_signalNames[s] ?? s),
                            backgroundColor: SdColors.surface2),
                    ]),
                    const SizedBox(height: 16),
                    const Text('حدود لازم تعرفها',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final s in _profile.limitations)
                        Chip(
                            avatar: const Icon(Icons.warning_amber_rounded,
                                size: 16, color: SdColors.amber),
                            label: Text(_limitNames[s] ?? s),
                            backgroundColor: SdColors.surface2),
                    ]),
                  ]))),
          if (_note != null) ...[
            const SizedBox(height: 14),
            SdCard(
                child: Row(children: [
              const Icon(Icons.info_rounded, color: SdColors.cyan),
              const SizedBox(width: 10),
              Expanded(child: Text(_note!)),
            ])),
          ],
        ]),
      );
}
