import 'package:flutter/material.dart';
import '../domain/platform_support.dart';
import '../ui/app_theme.dart';
import 'camera_screen.dart';
import 'consent_screen.dart';
import 'reports_screen.dart';
import 'sensor_status_screen.dart';
import 'trip_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final items = <(String, String, IconData, Color, Widget)>[
      ('ابدأ رحلة', 'اختر مركبتك وابدأ المراقبة الاستشارية',
          Icons.directions_car_rounded, SdColors.teal, const TripScreen()),
      ('معاينة الكاميرا', 'تأكد من زاوية الكاميرا قبل القيادة',
          Icons.videocam_rounded, SdColors.cyan, const CameraScreen()),
      ('حالة الحساسات', 'الكاميرا والساعة والبيانات الصحية',
          Icons.sensors_rounded, SdColors.amber, const SensorStatusScreen()),
      ('تقارير الرحلات', 'رحلاتك المحفوظة على جهازك فقط',
          Icons.insights_rounded, const Color(0xFFA78BFA), const ReportsScreen()),
      ('الموافقة والخصوصية', 'تحكم كامل في بياناتك وصلاحياتك',
          Icons.shield_rounded, const Color(0xFF34D399), const ConsentScreen()),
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
                SdEntrance(child: _hero(context, () => open(const TripScreen()))),
                const SizedBox(height: 22),
                SdEntrance(index: 1, child: Row(children: [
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
                        SdEntrance(index: i + 2,
                            child: _FeatureCard(item: items[i], onTap: open)),
                    ],
                  )
                else
                  for (var i = 0; i < items.length; i++) ...[
                    SdEntrance(index: i + 2,
                        child: _FeatureCard(item: items[i], onTap: open)),
                    const SizedBox(height: 12),
                  ],
                const SizedBox(height: 10),
                const SdEntrance(index: 8, child: SdCard(child: Row(children: [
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

  Widget _hero(BuildContext context, VoidCallback onStart) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: const LinearGradient(
            begin: Alignment.topRight, end: Alignment.bottomLeft,
            colors: [Color(0xFF0E2A3F), Color(0xFF0A1B2E), Color(0xFF071222)]),
          border: Border.all(color: SdColors.teal.withValues(alpha: .28)),
          boxShadow: [BoxShadow(color: SdColors.teal.withValues(alpha: .16),
              blurRadius: 36, offset: const Offset(0, 18))],
        ),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: CarRoadArtPainter())),
          Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Colors.transparent, const Color(0xFF071222).withValues(alpha: .55)]),
          ))),
          Padding(
            padding: const EdgeInsets.all(26),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: const LinearGradient(
                        colors: [SdColors.teal, SdColors.cyan])),
                  child: const Icon(Icons.shield_rounded,
                      color: Color(0xFF04211D), size: 30),
                ),
                const SizedBox(width: 14),
                const Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('SafeDrive AI', textDirection: TextDirection.ltr,
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900,
                            color: SdColors.text)),
                    Text('قيادة أذكى… وصول أكثر أمانًا',
                        style: TextStyle(color: SdColors.teal,
                            fontWeight: FontWeight.w700)),
                  ],
                )),
                const _Chip(icon: Icons.circle, label: 'جاهز', dot: true),
              ]),
              const SizedBox(height: 30),
              Text('عين ذكية ترافقك\nفي كل مشوار',
                  style: Theme.of(context).textTheme.displaySmall),
              const SizedBox(height: 10),
              const Text(
                'مراقبة استشارية للسائق بالكاميرا، وسياق صحي اختياري من '
                'ساعتك، وتنبيهات مفسّرة — كل ده على جهازك وبخصوصية كاملة.',
                style: TextStyle(color: SdColors.muted, fontSize: 15.5, height: 1.6)),
              const SizedBox(height: 18),
              const Row(children: [
                SdRiskGauge(),
                SizedBox(width: 18),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('حارسك الرقمي على الطريق',
                        style: TextStyle(fontSize: 17,
                            fontWeight: FontWeight.w900, color: SdColors.text)),
                    SizedBox(height: 6),
                    Text('تنبيهات مفسّرة لحظة بلحظة، من غير ما '
                        'تخرج بياناتك من جهازك.',
                        style: TextStyle(color: SdColors.muted, height: 1.6)),
                  ],
                )),
              ]),
              const SizedBox(height: 20),
              const Wrap(spacing: 8, runSpacing: 8, children: [
                _Chip(icon: Icons.videocam_rounded, label: 'كاميرا السائق'),
                _Chip(icon: Icons.watch_rounded, label: 'ساعة ذكية اختيارية'),
                _Chip(icon: Icons.offline_bolt_rounded, label: 'يعمل دون اتصال'),
              ]),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: onStart,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('ابدأ رحلتك الآن'),
              ),
            ]),
          ),
        ]),
      );
}

class _Chip extends StatelessWidget {
  final IconData icon; final String label; final bool dot;
  const _Chip({required this.icon, required this.label, this.dot = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .07),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: .12))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: dot ? 9 : 16,
              color: dot ? const Color(0xFF34D399) : SdColors.teal),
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
