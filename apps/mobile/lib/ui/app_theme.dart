import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// SafeDrive AI premium identity: deep green cockpit, vivid green and
/// warm amber — a night-driving cockpit feel. No paid assets/fonts;
/// Arabic system fonts are used via fallback.
abstract final class SdColors {
  static const bg = Color(0xFF04120B);
  static const bg2 = Color(0xFF071D12);
  static const surface = Color(0xFF0B2517);
  static const surface2 = Color(0xFF10331F);
  static const teal = Color(0xFF22E584);
  static const cyan = Color(0xFF2DD4BF);
  static const amber = Color(0xFFF5B544);
  static const text = Color(0xFFF2F7FC);
  static const muted = Color(0xFFA7C4B5);
  static const danger = Color(0xFFFF6B6B);
}

ThemeData safeDriveTheme() {
  const scheme = ColorScheme.dark(
    primary: SdColors.teal,
    secondary: SdColors.amber,
    tertiary: SdColors.cyan,
    surface: SdColors.surface,
    error: SdColors.danger,
    onPrimary: Color(0xFF04211D),
    onSurface: SdColors.text,
  );
  const fonts = ['Noto Kufi Arabic', 'Cairo', 'Segoe UI', 'Roboto'];
  TextStyle s(double size, FontWeight w, [Color c = SdColors.text]) =>
      TextStyle(
          fontSize: size,
          fontWeight: w,
          color: c,
          fontFamilyFallback: fonts,
          height: 1.45);
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: SdColors.bg,
    fontFamilyFallback: fonts,
    textTheme: TextTheme(
      displaySmall: s(34, FontWeight.w800),
      headlineMedium: s(26, FontWeight.w800),
      titleLarge: s(21, FontWeight.w700),
      titleMedium: s(17, FontWeight.w700),
      bodyLarge: s(16, FontWeight.w500),
      bodyMedium: s(14.5, FontWeight.w500, SdColors.muted),
      labelLarge: s(15, FontWeight.w700),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: SdColors.text,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: SdColors.text,
          fontFamilyFallback: fonts),
    ),
    cardTheme: CardTheme(
      color: SdColors.surface.withOpacity(.82),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: Colors.white.withOpacity(.08)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: SdColors.teal,
        foregroundColor: const Color(0xFF04211D),
        minimumSize: const Size.fromHeight(56),
        textStyle: s(16, FontWeight.w800, const Color(0xFF04211D)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((st) =>
          st.contains(WidgetState.selected) ? SdColors.bg : SdColors.muted),
      trackColor: WidgetStateProperty.resolveWith((st) =>
          st.contains(WidgetState.selected)
              ? SdColors.teal
              : SdColors.surface2),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: SdColors.surface,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withOpacity(.1))),
    ),
  );
}

/// Gradient night background with soft glows for every screen.
class SdBackground extends StatelessWidget {
  final Widget child;
  const SdBackground({super.key, required this.child});
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [SdColors.bg2, SdColors.bg, Color(0xFF08131F)],
          ),
        ),
        child: Stack(children: [
          Positioned(top: -120, left: -80, child: _glow(SdColors.teal, 280)),
          Positioned(
              bottom: -140, right: -60, child: _glow(SdColors.cyan, 320)),
          child,
        ]),
      );
  Widget _glow(Color c, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient:
                RadialGradient(colors: [c.withOpacity(.20), c.withOpacity(0)])),
      );
}

class SdScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final Widget? bottomBar;
  const SdScaffold(
      {super.key, required this.title, required this.body, this.bottomBar});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SdBackground(child: SafeArea(child: body)),
        bottomNavigationBar: bottomBar,
      );
}

/// Glass card with subtle border.
class SdCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const SdCard(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(20)});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    Colors.white.withOpacity(.10),
                    SdColors.surface.withOpacity(.72),
                    const Color(0xFF0A1728).withOpacity(.88),
                  ]),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: Colors.white.withOpacity(.14)),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(.38),
                    blurRadius: 32,
                    offset: const Offset(0, 16))
              ],
            ),
            child: child,
          ),
        ),
      );
}

class SdIconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  const SdIconBadge(
      {super.key, required this.icon, this.color = SdColors.teal});
  @override
  Widget build(BuildContext context) => Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
              colors: [color.withOpacity(.28), color.withOpacity(.10)]),
          border: Border.all(color: color.withOpacity(.35)),
        ),
        child: Icon(icon, color: color, size: 27),
      );
}

/// Fade + rise entrance, staggered by [index].
class SdEntrance extends StatelessWidget {
  final int index;
  final Widget child;
  const SdEntrance({super.key, this.index = 0, required this.child});
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 450 + index * 90),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: c),
      ),
      child: child,
    );
  }
}

/// Abstract road + shield artwork drawn in code (no image assets).
class RoadArtPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final road = Path()
      ..moveTo(size.width * .38, size.height)
      ..quadraticBezierTo(size.width * .46, size.height * .55, size.width * .47,
          size.height * .18)
      ..lineTo(size.width * .56, size.height * .18)
      ..quadraticBezierTo(
          size.width * .58, size.height * .55, size.width * .72, size.height)
      ..close();
    canvas.drawPath(road, Paint()..color = Colors.white.withOpacity(.07));
    final dash = Paint()
      ..color = SdColors.amber.withOpacity(.85)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 5; i++) {
      final t = i / 5;
      final y = size.height * (.28 + t * .66);
      final x = size.width * (.515 + math.pow(t, 2) * .035);
      canvas.drawLine(Offset(x, y), Offset(x, y + 10 + t * 18), dash);
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = SdColors.teal.withOpacity(.45);
    canvas.drawCircle(
        Offset(size.width * .52, size.height * .34), size.height * .24, ring);
    canvas.drawCircle(Offset(size.width * .52, size.height * .34),
        size.height * .34, ring..color = SdColors.cyan.withOpacity(.22));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Animated circular risk gauge (advisory context, never a diagnosis).
class SdRiskGauge extends StatelessWidget {
  final double value; // 0..1
  final String label;
  const SdRiskGauge({super.key, this.value = .18, this.label = 'مستوى الخطر'});
  @override
  Widget build(BuildContext context) => Semantics(
        label: '$label ${(value.clamp(0, 1) * 100).round()} بالمئة',
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0, 1)),
          duration: MediaQuery.of(context).disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 1400),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => SizedBox(
            width: 132,
            height: 132,
            child: Stack(alignment: Alignment.center, children: [
              CustomPaint(
                  size: const Size(132, 132), painter: _GaugePainter(v)),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${(v * 100).round()}٪',
                    style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: SdColors.text)),
                Text(label,
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: SdColors.muted)),
                const Text('منخفض',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: SdColors.teal)),
              ]),
            ]),
          ),
        ),
      );
}

class _GaugePainter extends CustomPainter {
  final double v;
  _GaugePainter(this.v);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withOpacity(.10);
    canvas.drawArc(rect.deflate(8), math.pi * .75, math.pi * 1.5, false, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        startAngle: math.pi * .75,
        endAngle: math.pi * 2.25,
        colors: [SdColors.teal, SdColors.cyan, SdColors.amber],
      ).createShader(rect);
    canvas.drawArc(
        rect.deflate(8), math.pi * .75, math.pi * 1.5 * v, false, arc);
    for (var i = 0; i <= 10; i++) {
      final a = math.pi * .75 + math.pi * 1.5 * i / 10;
      final c = rect.center;
      final p1 = c + Offset(math.cos(a), math.sin(a)) * (size.width / 2 - 20);
      final p2 = c + Offset(math.cos(a), math.sin(a)) * (size.width / 2 - 15);
      canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = Colors.white.withOpacity(.35)
            ..strokeWidth = 1.6);
    }
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) => old.v != v;
}

/// Cinematic detailed car + night road illustration, drawn in code.
class CarRoadArtPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // stars
    final star = Paint()..color = Colors.white.withOpacity(.55);
    for (var i = 0; i < 42; i++) {
      final x = (i * 73 % 100) / 100 * w;
      final y = (i * 37 % 42) / 100 * h;
      canvas.drawCircle(Offset(x, y), i % 5 == 0 ? 1.6 : .9, star);
    }
    // moon glow
    canvas.drawCircle(Offset(w * .84, h * .16), 34,
        Paint()..color = SdColors.cyan.withOpacity(.16));
    canvas.drawCircle(Offset(w * .84, h * .16), 17,
        Paint()..color = const Color(0xFFE8F6FF).withOpacity(.9));
    // distant skyline
    final sky = Paint()..color = const Color(0xFF0D2138).withOpacity(.85);
    for (var i = 0; i < 9; i++) {
      final bw = w / 9;
      final bh = h * (.10 + (i % 4) * .035);
      canvas.drawRect(Rect.fromLTWH(i * bw, h * .58 - bh, bw - 3, bh), sky);
    }
    // road perspective
    final road = Path()
      ..moveTo(w * .06, h)
      ..lineTo(w * .40, h * .58)
      ..lineTo(w * .62, h * .58)
      ..lineTo(w * .98, h)
      ..close();
    canvas.drawPath(road, Paint()..color = const Color(0xFF0A1424));
    final edge = Paint()
      ..color = SdColors.teal.withOpacity(.75)
      ..strokeWidth = 2.4;
    canvas.drawLine(Offset(w * .06, h), Offset(w * .40, h * .58), edge);
    canvas.drawLine(Offset(w * .98, h), Offset(w * .62, h * .58), edge);
    final dash = Paint()
      ..color = SdColors.amber
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 5; i++) {
      final t = i / 5;
      final y = h * (.62 + t * .34);
      dash.strokeWidth = 2 + t * 5;
      canvas.drawLine(
          Offset(w * .51, y), Offset(w * .51, y + 6 + t * 16), dash);
    }
    // headlight beams
    final beam = Paint()..color = SdColors.amber.withOpacity(.13);
    canvas.drawPath(
        Path()
          ..moveTo(w * .34, h * .80)
          ..lineTo(w * .10, h)
          ..lineTo(w * .40, h)
          ..close(),
        beam);
    canvas.drawPath(
        Path()
          ..moveTo(w * .68, h * .80)
          ..lineTo(w * .64, h)
          ..lineTo(w * .94, h)
          ..close(),
        beam);
    // car body (rear view silhouette)
    final car = Path()
      ..moveTo(w * .28, h * .86)
      ..quadraticBezierTo(w * .28, h * .72, w * .38, h * .70)
      ..quadraticBezierTo(w * .42, h * .58, w * .51, h * .58)
      ..quadraticBezierTo(w * .60, h * .58, w * .64, h * .70)
      ..quadraticBezierTo(w * .74, h * .72, w * .74, h * .86)
      ..quadraticBezierTo(w * .74, h * .90, w * .68, h * .90)
      ..lineTo(w * .34, h * .90)
      ..quadraticBezierTo(w * .28, h * .90, w * .28, h * .86)
      ..close();
    canvas.drawPath(
        car,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1D3A57), Color(0xFF081426)],
          ).createShader(Rect.fromLTWH(w * .28, h * .58, w * .46, h * .32)));
    canvas.drawPath(
        car,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = SdColors.teal.withOpacity(.65));
    // rear window
    final win = Path()
      ..moveTo(w * .40, h * .70)
      ..quadraticBezierTo(w * .44, h * .61, w * .51, h * .61)
      ..quadraticBezierTo(w * .58, h * .61, w * .62, h * .70)
      ..close();
    canvas.drawPath(win, Paint()..color = SdColors.cyan.withOpacity(.30));
    // tail lights + plate + wheels
    final tail = Paint()..color = const Color(0xFFFF4D5E);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(w * .31, h * .78, w * .11, h * .028),
            const Radius.circular(6)),
        tail);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(w * .60, h * .78, w * .11, h * .028),
            const Radius.circular(6)),
        tail);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(w * .46, h * .80, w * .10, h * .045),
            const Radius.circular(4)),
        Paint()..color = Colors.white.withOpacity(.88));
    final wheel = Paint()..color = const Color(0xFF02060D);
    canvas.drawCircle(Offset(w * .34, h * .90), w * .045, wheel);
    canvas.drawCircle(Offset(w * .68, h * .90), w * .045, wheel);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
