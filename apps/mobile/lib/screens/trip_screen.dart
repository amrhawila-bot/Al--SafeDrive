import 'package:flutter/material.dart';
import '../data/local_store.dart';
import '../domain/vehicle_profile.dart';
import '../ui/app_theme.dart';
import 'driver_monitor.dart';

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
  'lighting': 'الإضاءة الضعيفة', 'glasses': 'النظارات',
  'occlusion': 'حجب الوجه', 'helmet hides face': 'الخوذة تخفي الوجه',
  'vibration': 'الاهتزاز', 'camera angle': 'زاوية الكاميرا',
  'passenger occlusion': 'حجب الركاب للرؤية',
  'cab height': 'ارتفاع الكابينة', 'night driving': 'القيادة الليلية',
};

class TripScreen extends StatefulWidget {
  const TripScreen({super.key});
  @override State<TripScreen> createState() => _TripScreenState();
}

class _TripScreenState extends State<TripScreen> {
  final _store = LocalStore();
  VehicleProfile _profile = vehicleProfiles.first;
  int? _tripId;
  bool _busy = false;
  String? _note;
  bool get _running => _tripId != null;

  Future<void> _toggle() async {
    setState(() { _busy = true; _note = null; });
    try {
      if (_running) {
        await _store.endTrip(_tripId!);
        if (mounted) { setState(() { _tripId = null;
          _note = 'انتهت الرحلة واتحفظت في تقاريرك.'; }); }
      } else {
        final id = await _store.startTrip(_profile.type.name);
        if (mounted) { setState(() { _tripId = id;
          _note = 'الرحلة شغالة ومراقبة النعاس بالكاميرا مفعّلة.'; }); }
      }
    } catch (_) {
      // Honest fallback: never pretend a trip was saved.
      if (mounted) { setState(() =>
          _note = 'تعذر حفظ الرحلة على هذا الجهاز.'); }
    } finally {
      if (mounted) { setState(() => _busy = false); }
    }
  }

  @override Widget build(BuildContext context) => SdScaffold(
    title: 'رحلتي',
    body: ListView(padding: const EdgeInsets.all(20), children: [
      SdEntrance(child: SdCard(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SdIconBadge(icon: _vehicleIcons[_profile.type]!),
            const SizedBox(width: 14),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_running ? 'رحلة جارية الآن' : 'جاهز للانطلاق؟',
                    style: Theme.of(context).textTheme.titleLarge),
                Text(_running
                    ? 'بنرافقك بتنبيهات استشارية فقط.'
                    : 'اختر نوع مركبتك عشان نضبط الإشارات والحدود.'),
              ])),
            if (_running)
              const Icon(Icons.circle, size: 12, color: Color(0xFF34D399)),
          ]),
        ]))),
      const SizedBox(height: 18),
      Text('نوع المركبة', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (final p in vehicleProfiles)
          ChoiceChip(
            avatar: Icon(_vehicleIcons[p.type], size: 19,
                color: p == _profile ? SdColors.bg : SdColors.teal),
            label: Text(_vehicleNames[p.type]!),
            selected: p == _profile,
            selectedColor: SdColors.teal,
            backgroundColor: SdColors.surface,
            labelStyle: TextStyle(fontWeight: FontWeight.w700,
                color: p == _profile ? SdColors.bg : SdColors.text),
            side: BorderSide(color: Colors.white.withValues(alpha: .12)),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            onSelected: _running ? null : (_) => setState(() => _profile = p),
          ),
      ]),
      const SizedBox(height: 18),
      SdEntrance(index: 1, child: SdCard(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('الإشارات المدعومة',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in _profile.supportedSignals)
              Chip(avatar: const Icon(Icons.check_rounded, size: 16,
                    color: SdColors.teal),
                  label: Text(_signalNames[s] ?? s),
                  backgroundColor: SdColors.surface2),
          ]),
          const SizedBox(height: 16),
          const Text('حدود لازم تعرفها',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in _profile.limitations)
              Chip(avatar: const Icon(Icons.warning_amber_rounded, size: 16,
                    color: SdColors.amber),
                  label: Text(_limitNames[s] ?? s),
                  backgroundColor: SdColors.surface2),
          ]),
        ]))),
      if (_running) ...[
        const SizedBox(height: 18),
        const DriverMonitor(),
      ],
      const SizedBox(height: 22),
      FilledButton.icon(
        onPressed: _busy ? null : _toggle,
        icon: Icon(_running ? Icons.stop_rounded : Icons.play_arrow_rounded),
        label: Text(_busy ? 'جارٍ الحفظ…'
            : _running ? 'إنهاء الرحلة' : 'بدء الرحلة'),
      ),
      if (_note != null) ...[
        const SizedBox(height: 14),
        SdCard(child: Row(children: [
          const Icon(Icons.info_rounded, color: SdColors.cyan),
          const SizedBox(width: 10), Expanded(child: Text(_note!)),
        ])),
      ],
    ]),
  );
}
