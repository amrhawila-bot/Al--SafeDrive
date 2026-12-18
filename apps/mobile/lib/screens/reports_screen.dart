import 'package:flutter/material.dart';
import '../data/local_store.dart';
import '../ui/app_theme.dart';

const _vehicleNames = {
  'passengerCar': 'سيارة ملاكي', 'motorcycle': 'موتوسيكل',
  'busMinibus': 'أتوبيس / ميكروباص', 'truck': 'شاحنة',
};

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _store = LocalStore();
  List<TripRecord>? _trips;
  String? _error;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final trips = await _store.listTrips();
      if (mounted) { setState(() => _trips = trips); }
    } catch (_) {
      if (mounted) { setState(() =>
          _error = 'تعذر قراءة التقارير المحفوظة على هذا الجهاز.'); }
    }
  }

  String _fmt(DateTime d) {
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${l.year}-${two(l.month)}-${two(l.day)}  ${two(l.hour)}:${two(l.minute)}';
  }

  @override Widget build(BuildContext context) => SdScaffold(
    title: 'تقارير الرحلات',
    body: _error != null
        ? Center(child: Padding(padding: const EdgeInsets.all(24),
            child: SdCard(child: Text(_error!))))
        : _trips == null
            ? const Center(child: CircularProgressIndicator())
            : _trips!.isEmpty
                ? const Center(child: Padding(
                    padding: EdgeInsets.all(24),
                    child: SdCard(child: Column(mainAxisSize: MainAxisSize.min,
                      children: [
                        SdIconBadge(icon: Icons.route_rounded),
                        SizedBox(height: 14),
                        Text('لسه مفيش رحلات',
                            style: TextStyle(fontSize: 19,
                                fontWeight: FontWeight.w800)),
                        SizedBox(height: 6),
                        Text('ابدأ أول رحلة من الشاشة الرئيسية، '
                            'وهتظهر هنا محفوظة على جهازك فقط.'),
                      ]))))
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: _trips!.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final t = _trips![i];
                      final done = t.endedAt != null;
                      return SdEntrance(index: i, child: SdCard(child: Row(
                        children: [
                          SdIconBadge(icon: Icons.route_rounded,
                              color: done ? SdColors.teal : SdColors.amber),
                          const SizedBox(width: 14),
                          Expanded(child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('رحلة ${_vehicleNames[t.vehicleType] ?? t.vehicleType}',
                                  style: Theme.of(context).textTheme.titleMedium),
                              const SizedBox(height: 3),
                              Text('بدأت: ${_fmt(t.startedAt)}'),
                              Text(done ? 'انتهت: ${_fmt(t.endedAt!)}'
                                  : 'لسه جارية'),
                            ])),
                        ])));
                    },
                  ),
  );
}
