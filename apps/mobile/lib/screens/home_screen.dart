import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../data/local_store.dart';
import '../domain/platform_support.dart';
import '../ui/app_theme.dart';
import '../ui/logo.dart';
import 'assistance_screen.dart';
import 'camera_screen.dart';
import 'consent_screen.dart';
import 'reports_screen.dart';
import 'sensor_status_screen.dart';
import 'trip_screen.dart';

/// Dark-green cockpit dashboard (owner's reference): live header,
/// map panel, real speed/trips/score from this device only —
/// nothing is fabricated; empty states say so plainly.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<TripRecord> _trips = const [];
  int _alerts = 0;
  double? _speedKmh;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = LocalStore();
    try {
      final trips = await store.listTrips();
      final alerts = await store.countAlerts();
      if (mounted) {
        setState(() {
          _trips = trips;
          _alerts = alerts;
          _loaded = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
    // Real speed only when permission was already granted; never
    // prompt from the home screen.
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.always ||
          perm == LocationPermission.whileInUse) {
        final pos = await Geolocator.getLastKnownPosition();
        if (pos != null && mounted) {
          setState(() => _speedKmh =
              (pos.speed * 3.6).clamp(0, 300).toDouble());
        }
      }
    } catch (_) {}
  }

  int get _completed =>
      _trips.where((t) => t.endedAt != null).length;

  /// Transparent score: 100 minus 5 per recorded alert, only
  /// after at least one completed trip. Null = no data yet.
  int? get _score => _completed == 0
      ? null
      : math.max(0, 100 - _alerts * 5);

  List<int> get _last7Days {
    final now = DateTime.now();
    return List.generate(7, (i) {
      final day = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: 6 - i));
      return _trips.where((t) {
        final d = t.startedAt.toLocal();
        return d.year == day.year &&
            d.month == day.month &&
            d.day == day.day;
      }).length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = <(String, String, IconData, Color, Widget)>[
      ('ابدأ رحلة', 'اختر مركبتك وابدأ المراقبة الاستشارية',
          Icons.directions_car_rounded, SdColors.teal, const TripScreen()),
      ('معاينة الكاميرا', 'تأكد من زاوية الكاميرا قبل القيادة',
          Icons.videocam_rounded, SdColors.cyan, const CameraScreen()),
      ('حالة الحساسات', 'الكاميرا والساعة والبيانات الصحية',
          Icons.sensors_rounded, SdColors.amber, const SensorStatusScreen()),
      ('مساعدة على الطريق', 'طوارئ ومساعدة حقيقية بالاتصال',
          Icons.support_agent_rounded, SdColors.danger,
          const AssistanceScreen()),
      ('تقارير الرحلات', 'رحلاتك المحفوظة على جهازك فقط',
          Icons.insights_rounded, const Color(0xFFA78BFA), const ReportsScreen()),
      ('الموافقة والخصوصية', 'تحكم كامل في بياناتك وصلاحياتك',
          Icons.shield_rounded, SdColors.teal, const ConsentScreen()),
    ];
    void open(Widget s) => Navigator.push(
        context, MaterialPageRoute(builder: (_) => s));
    return Scaffold(
      body: SdBackground(child: SafeArea(child: LayoutBuilder(
        builder: (context, c) {
          final wide = PlatformSupport.isWideLayout(c.maxWidth);
          return Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
              children: [
                SdEntrance(child: _header()),
                const SizedBox(height: 18),
                SdEntrance(index: 1, child: _mapPanel(context, open)),
                const SizedBox(height: 16),
                SdEntrance(index: 2, child: _statsRow(context)),
                const SizedBox(height: 16),
                SdEntrance(index: 3, child: _scoreCard(context)),
                const SizedBox(height: 16),
                SdEntrance(index: 4, child: _insightsCard(context)),
                const SizedBox(height: 22),
                SdEntrance(index: 5, child: Row(children: [
                  Text('خدمات السلامة',
                      style: Theme.of(context).textTheme.titleLarge),
                  const Spacer(),
                  const _Chip(icon: Icons.lock_rounded, label: 'خصوصية أولًا'),
                ])),
                const SizedBox(height: 14),
                if (wide)
                  GridView.count(
                    crossAxisCount: 3, shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 16, crossAxisSpacing: 16,
                    childAspectRatio: 1.45,
                    children: [
                      for (var i = 0; i < items.length; i++)
                        SdEntrance(index: i + 6,
                            child: _FeatureCard(item: items[i], onTap: open)),
                    ],
                  )
                else
                  for (var i = 0; i < items.length; i++) ...[
                    SdEntrance(index: i + 6,
                        child: _FeatureCard(item: items[i], onTap: open)),
                    const SizedBox(height: 12),
                  ],
                const SizedBox(height: 10),
                const SdEntrance(index: 13, child: SdCard(child: Row(children: [
                  SdIconBadge(icon: Icons.info_rounded, color: SdColors.amber),
                  SizedBox(width: 14),
                  Expanded(child: Text(
                    'تنبيه استشاري فقط: التطبيق لا يتحكم أبدًا في الدركسيون '
                    'أو الفرامل أو البنزين، والكاميرا تعمل من غير ساعة.')),
                ]))),
              ],
            ),
          ));
        },
      ))),
    );
  }

  Widget _header() => const Row(children: [
        SdLogo(size: 46),
        SizedBox(width: 12),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('SafeDrive AI', textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900,
                    color: SdColors.text)),
            Row(children: [
              Icon(Icons.circle, size: 8, color: SdColors.teal),
              SizedBox(width: 6),
              Text('جاهز للقيادة الآمنة',
                  style: TextStyle(color: SdColors.teal,
                      fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
          ],
        )),
        _Chip(icon: Icons.shield_rounded, label: 'على جهازك فقط'),
      ]);

  Widget _mapPanel(BuildContext context, void Function(Widget) open) =>
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            begin: Alignment.topRight, end: Alignment.bottomLeft,
            colors: [Color(0xFF0C2E1B), Color(0xFF071D12), Color(0xFF04120B)]),
          border: Border.all(color: SdColors.teal.withOpacity(.30)),
          boxShadow: [BoxShadow(color: SdColors.teal.withOpacity(.14),
              blurRadius: 36, offset: const Offset(0, 18))],
        ),
        child: Stack(children: [
          const Positioned.fill(
              child: CustomPaint(painter: _MapArtPainter())),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                _Chip(icon: Icons.radar_rounded,
                    label: 'رادار قبلها بـ 1.5 كم'),
                SizedBox(width: 8),
                _Chip(icon: Icons.videocam_rounded,
                    label: 'مراقبة النعاس'),
              ]),
              const SizedBox(height: 44),
              Text('عين ذكية ترافقك\nفي كل مشوار',
                  style: Theme.of(context).textTheme.displaySmall),
              const SizedBox(height: 10),
              const Text(
                'ابدأ رحلة لتفعيل التتبع الحي وتنبيهات الرادار '
                'ومراقبة الكاميرا — كل ده على جهازك وبخصوصية كاملة.',
                style: TextStyle(
                    color: SdColors.muted, fontSize: 15.5, height: 1.6)),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => open(const TripScreen()),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('ابدأ رحلتك الآن'),
              ),
            ]),
          ),
        ]),
      );

  Widget _statsRow(BuildContext context) => Row(children: [
        Expanded(child: _statCard(
          icon: Icons.speed_rounded,
          label: 'سرعتك الحالية',
          value: _speedKmh == null
              ? '—'
              : '${_speedKmh!.round()} كم/س',
          note: _speedKmh == null
              ? 'تظهر أثناء الرحلة'
              : 'من GPS جهازك',
        )),
        const SizedBox(width: 12),
        Expanded(child: _statCard(
          icon: Icons.route_rounded,
          label: 'رحلات مكتملة',
          value: _loaded ? '$_completed' : '…',
          note: 'محفوظة على جهازك',
        )),
        const SizedBox(width: 12),
        Expanded(child: _statCard(
          icon: Icons.notifications_active_rounded,
          label: 'تنبيهات مسجلة',
          value: _loaded ? '$_alerts' : '…',
          note: 'من رحلاتك الفعلية',
        )),
      ]);

  Widget _statCard({required IconData icon, required String label,
      required String value, required String note}) =>
      SdCard(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: SdColors.teal, size: 22),
          const SizedBox(height: 10),
          Text(label,
              style: const TextStyle(
                  color: SdColors.muted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(value,
              style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: SdColors.text)),
          Text(note,
              style: const TextStyle(
                  color: SdColors.muted, fontSize: 12)),
        ],
      ));

  Widget _scoreCard(BuildContext context) {
    final score = _score;
    return SdCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(children: [
          Expanded(child: Text('نتيجة السلامة العامة',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          SdLogo(size: 30),
        ]),
        const SizedBox(height: 12),
        if (score == null)
          const Text(
            '— لا توجد رحلات مكتملة بعد، فلا توجد نتيجة. '
            'أكمل أول رحلة وستظهر نتيجتك الحقيقية هنا.',
            style: TextStyle(color: SdColors.muted, height: 1.6))
        else ...[
          Text('$score / 100',
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: SdColors.teal)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: score / 100,
              minHeight: 8,
              backgroundColor: Colors.white.withOpacity(0.08),
              color: SdColors.teal,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'محسوبة بشفافية: 100 ناقص 5 عن كل تنبيه مسجل '
            '($_alerts تنبيه في $_completed رحلة مكتملة).',
            style: const TextStyle(color: SdColors.muted, height: 1.6)),
        ],
      ],
    ));
  }

  Widget _insightsCard(BuildContext context) {
    final days = _last7Days;
    final maxV = math.max(1, days.fold(0, math.max));
    const names = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء',
      'الأربعاء', 'الخميس', 'الجمعة'];
    final now = DateTime.now();
    return SdCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('رحلات آخر 7 أيام',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 4),
        const Text('من رحلاتك المحفوظة فعليًا على الجهاز',
            style: TextStyle(color: SdColors.muted, fontSize: 13)),
        const SizedBox(height: 16),
        SizedBox(
          height: 110,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('${days[i]}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: SdColors.teal)),
                    const SizedBox(height: 6),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 600),
                      height: 14 + 56 * (days[i] / maxV),
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: days[i] == 0
                              ? [Colors.white.withOpacity(0.08),
                                  Colors.white.withOpacity(0.08)]
                              : [SdColors.teal.withOpacity(0.55),
                                  SdColors.teal],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      names[now
                          .subtract(Duration(days: 6 - i))
                          .weekday % 7],
                      style: const TextStyle(
                          color: SdColors.muted, fontSize: 11),
                    ),
                  ],
                )),
            ],
          ),
        ),
      ],
    ));
  }
}

/// Stylized dark map: roads, blocks and a route line. Decorative
/// only — live tracking starts with a trip.
class _MapArtPainter extends CustomPainter {
  const _MapArtPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final road = Paint()
      ..color = const Color(0xFF22E584).withOpacity(0.10)
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    final roadThin = Paint()
      ..color = Colors.white.withOpacity(0.05)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    final w = size.width, h = size.height;
    canvas.drawLine(Offset(-20, h * 0.78), Offset(w * 0.55, h * 0.30), road);
    canvas.drawLine(Offset(w * 0.30, h + 20), Offset(w * 0.85, h * 0.05), road);
    canvas.drawLine(Offset(-20, h * 0.35), Offset(w + 20, h * 0.55), roadThin);
    canvas.drawLine(Offset(w * 0.15, -20), Offset(w * 0.45, h + 20), roadThin);
    canvas.drawLine(Offset(w * 0.65, -20), Offset(w * 0.55, h + 20), roadThin);
    final route = Paint()
      ..color = const Color(0xFF22E584).withOpacity(0.75)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(w * 0.08, h * 0.86)
      ..cubicTo(w * 0.35, h * 0.62, w * 0.45, h * 0.55, w * 0.72, h * 0.28);
    canvas.drawPath(path, route);
    final dot = Paint()..color = const Color(0xFF22E584);
    canvas.drawCircle(Offset(w * 0.72, h * 0.28), 7, dot);
    canvas.drawCircle(
        Offset(w * 0.72, h * 0.28),
        15,
        Paint()
          ..color = const Color(0xFF22E584).withOpacity(0.25));
    canvas.drawCircle(Offset(w * 0.08, h * 0.86), 5,
        Paint()..color = Colors.white.withOpacity(0.85));
  }

  @override
  bool shouldRepaint(_MapArtPainter old) => false;
}

class _Chip extends StatelessWidget {
  final IconData icon; final String label;
  const _Chip({required this.icon, required this.label});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.07),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withOpacity(.12))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: SdColors.teal),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12.5,
              fontWeight: FontWeight.w700, color: SdColors.text)),
        ]),
      );
}

class _FeatureCard extends StatelessWidget {
  final (String, String, IconData, Color, Widget) item;
  final void Function(Widget) onTap;
  const _FeatureCard({required this.item, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final (title, subtitle, icon, color, screen) = item;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => onTap(screen),
        child: SdCard(child: Row(children: [
          SdIconBadge(icon: icon, color: color),
          const SizedBox(width: 14),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 3),
              Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
            ],
          )),
          const Icon(Icons.chevron_left_rounded, color: SdColors.muted),
        ])),
      ),
    );
  }
}
