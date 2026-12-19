import 'package:flutter/material.dart';
import '../data/health_bridge.dart';
import '../domain/sensor_event.dart';
import '../ui/app_theme.dart';

/// Honest Arabic availability states; nothing is fabricated.
/// Wearable readings are context only, never a diagnosis.
class SensorStatusScreen extends StatefulWidget {
  const SensorStatusScreen({super.key});
  @override
  State<SensorStatusScreen> createState() => _SensorStatusScreenState();
}

class _SensorStatusScreenState extends State<SensorStatusScreen> {
  final _bridge = HealthBridge();
  HealthStatus? _status;
  List<HealthReading> _readings = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final status = await _bridge.status();
    final readings = status.permission == HealthPermission.granted
        ? await _bridge.readLatest(hours: 24 * 7)
        : const <HealthReading>[];
    if (!mounted) return;
    setState(() {
      _status = status;
      _readings = readings;
      _loading = false;
    });
  }

  Future<void> _request() async {
    await _bridge.requestPermissions();
    await _refresh();
  }

  Future<void> _connectWatch() async {
    await _bridge.requestPermissions();
    await _refresh();
    if (_readings.isEmpty) await _bridge.openHealthSettings();
  }

  String _statusText(HealthStatus s) {
    final avail = switch (s.availability) {
      HealthAvailability.available => 'متاحة',
      HealthAvailability.unavailable => 'غير متاحة على هذا الجهاز',
      HealthAvailability.updateRequired => 'محتاجة تحديث مزوّد الخدمة',
      HealthAvailability.unknown => 'غير معروفة',
    };
    final perm = switch (s.permission) {
      HealthPermission.granted => 'والإذن ممنوح',
      HealthPermission.denied => 'والإذن مرفوض',
      HealthPermission.notRequested => 'ولسه ما طلبناش الإذن',
      HealthPermission.unknown => 'وحالة الإذن غير معروفة',
    };
    final platform = switch (s.platform) {
      'android' => 'أندرويد — Health Connect',
      'ios' => 'آيفون — HealthKit',
      _ => 'هذا الجهاز',
    };
    return '$platform: $avail $perm';
  }

  String _typeName(String t) => switch (t) {
        'heart_rate' => 'نبض القلب',
        'steps' => 'الخطوات',
        'sleep_minutes' => 'النوم (دقائق)',
        'spo2' => 'تشبع الأكسجين',
        'skin_temperature' => 'حرارة الجلد',
        _ => t,
      };

  String _qualityName(DataQuality q) => switch (q) {
        DataQuality.good => 'حديثة',
        DataQuality.stale => 'قديمة',
        DataQuality.degraded => 'جودتها منخفضة',
        DataQuality.missing => 'مفقودة',
        DataQuality.denied => 'مرفوضة',
      };

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().toUtc();
    final granted = _status?.permission == HealthPermission.granted;
    return SdScaffold(
      title: 'حالة الحساسات',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(20), children: [
              SdEntrance(
                  child: _tile(
                      icon: Icons.videocam_rounded,
                      color: SdColors.cyan,
                      title: 'الكاميرا',
                      subtitle: 'بتتفحص من شاشة معاينة الكاميرا، '
                          'وبتشتغل من غير ساعة.')),
              const SizedBox(height: 12),
              SdEntrance(
                  index: 1,
                  child: _tile(
                    icon: Icons.watch_rounded,
                    color: SdColors.amber,
                    title: 'بيانات الساعة الصحية',
                    subtitle:
                        _status == null ? 'غير معروفة' : _statusText(_status!),
                    trailing: granted
                        ? IconButton(
                            icon: const Icon(Icons.refresh_rounded),
                            onPressed: _refresh)
                        : TextButton(
                            onPressed: _request,
                            child: const Text('اطلب الإذن')),
                  )),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _connectWatch,
                icon: const Icon(Icons.watch_rounded),
                label: Text(_readings.any((r) => r.looksLikeWatch)
                    ? 'الساعة متصلة فعليًا ✓ — تحديث القراءات'
                    : 'ربط الساعة'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final opened = await _bridge.openSamsungHealth();
                  if (!opened && mounted) {
                    messenger.showSnackBar(const SnackBar(
                        content: Text(
                            'Samsung Health مش موجود على الجهاز ده')));
                  }
                },
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('افتح Samsung Health لتفعيل المزامنة'),
              ),
              const SizedBox(height: 12),
              SdCard(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('خطوات ربط الساعة (بالحالة الحقيقية)',
                      style:
                          TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                  const SizedBox(height: 10),
                  _step('الساعة مقترنة ومتزامنة في Samsung Health',
                      _readings.any((r) => r.looksLikeWatch)),
                  _step('إذن Health Connect ممنوح لـ SafeDrive', granted),
                  _step('قراءات وصلت فعليًا من Health Connect',
                      _readings.isNotEmpty),
                  _step('نبض قلب وصل (غالبًا من الساعة)',
                      _readings.any((r) => r.type == 'heart_rate')),
                  const SizedBox(height: 8),
                  const Text(
                      'الترتيب: ١) Samsung Health: تأكد إن الساعة متزامنة. '
                      '٢) Samsung Health ← الإعدادات ← Health Connect ← فعّل المزامنة واسمح بكل الأنواع. '
                      '٣) هنا اضغط «ربط الساعة» واسمح بالإذن. '
                      '٤) البس الساعة وخليها تقيس النبض، وبعدين حدّث. '
                      'الساعة ما بتتوصلش بالتطبيق مباشرة؛ Android/Health Connect ما بيعرضش قائمة ساعات للاقتران جوه التطبيق، فالاقتران في Samsung Health والبيانات بتيجي عن طريق Health Connect — ومش هنقول «متصلة» إلا لما توصل قراءة جهازها ساعة فعليًا.',
                      style: TextStyle(height: 1.6)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    OutlinedButton.icon(
                      onPressed: () => _bridge.openHealthSettings(),
                      icon: const Icon(Icons.health_and_safety_rounded),
                      label: const Text('إعدادات Health Connect'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('تحديث الحالة'),
                    ),
                  ]),
                ],
              )),
              const SizedBox(height: 18),
              SdCard(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('مصادر البيانات اللي وصلت فعليًا',
                      style:
                          TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                  const SizedBox(height: 8),
                  if (_readings.isEmpty)
                    const Text(
                        'لسه مفيش مصدر وصل. Health Connect ما بيعرضش قائمة ساعات للاقتران من جوه التطبيق؛ الاقتران بيتم في Samsung Health، وهنا بنعرض المصدر الحقيقي لكل قراءة بعد ما توصل.',
                        style: TextStyle(height: 1.6))
                  else ...[
                    for (final source
                        in _readings.map((r) => r.sourceLabel).toSet())
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(children: [
                          const Icon(Icons.check_circle_rounded,
                              color: SdColors.teal, size: 19),
                          const SizedBox(width: 8),
                          Expanded(child: Text(source)),
                        ]),
                      ),
                    if (!_readings.any((r) => r.looksLikeWatch))
                      const Text(
                          'ملحوظة: القراءات الحالية مش مثبت إنها من ساعة (ممكن تكون من الموبايل)، فمش هنقول الساعة متصلة لحد ما توصل قراءة جهازها ساعة فعليًا.',
                          style: TextStyle(color: SdColors.amber, height: 1.6)),
                  ],
                ],
              )),
              const SizedBox(height: 18),
              Text('أحدث القراءات',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              if (granted &&
                  !_readings.any((r) => r.type == 'heart_rate')) ...[
                const SdCard(
                    child: Text(
                        'تشخيص: مفيش نبض قلب واصل من الساعة. ده غالبًا لأن مزامنة Samsung Health مع Health Connect مش مفعّلة لنوع نبض القلب، أو الساعة لسه ما زامنتش. '
                        'فعّل كل الأنواع في Samsung Health ← الإعدادات ← Health Connect، والبس الساعة وخليها تقيس النبض، وبعدين ارجع وحدّث هنا.',
                        style: TextStyle(height: 1.6, color: SdColors.amber))),
                const SizedBox(height: 12),
              ],
              if (_readings.isEmpty)
                const SdCard(
                    child: Row(children: [
                  SdIconBadge(
                      icon: Icons.heart_broken_rounded, color: SdColors.muted),
                  SizedBox(width: 14),
                  Expanded(
                      child:
                          Text('مفيش قراءات متاحة دلوقتي (مفقودة أو مرفوضة أو '
                              'غير مدعومة) — ومش هنختلق أي رقم.')),
                ]))
              else
                for (final r in _readings) ...[
                  _tile(
                      icon: Icons.favorite_rounded,
                      color: SdColors.danger,
                      title:
                          '${_typeName(r.type)}: ${r.value.round()} ${r.unit == 'count' ? 'خطوة' : r.unit}',
                      subtitle: 'المصدر الفعلي: ${r.sourceLabel} · الجودة: '
                          '${_qualityName(r.qualityAt(now))} · '
                          '${r.timestamp.toLocal()}'),
                  const SizedBox(height: 12),
                ],
              const SizedBox(height: 6),
              _tile(
                  icon: Icons.directions_run_rounded,
                  color: const Color(0xFFA78BFA),
                  title: 'حساسات الحركة',
                  subtitle: 'حساس التسارع شغال أثناء الرحلة لاكتشاف الحفر والمطبات بعد ما تعديها.'),
              const SizedBox(height: 12),
              _tile(
                  icon: Icons.cloud_off_rounded,
                  color: const Color(0xFF34D399),
                  title: 'الخادم والمزامنة',
                  subtitle: 'غير متصل بالتصميم؛ كل حاجة محلية على جهازك.'),
            ]),
    );
  }

  Widget _step(String label, bool done) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Row(children: [
          Icon(done ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: done ? SdColors.teal : SdColors.muted, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
          Text(done ? 'تم ✓' : 'لسه',
              style: TextStyle(
                  color: done ? SdColors.teal : SdColors.amber,
                  fontWeight: FontWeight.w800)),
        ]),
      );

  Widget _tile(
          {required IconData icon,
          required Color color,
          required String title,
          required String subtitle,
          Widget? trailing}) =>
      SdCard(
          child: Row(children: [
        SdIconBadge(icon: icon, color: color),
        const SizedBox(width: 14),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 3),
          Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
        ])),
        if (trailing != null) trailing,
      ]));
}
