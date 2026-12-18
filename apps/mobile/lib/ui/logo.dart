import 'package:flutter/material.dart';

/// SafeDrive shield-S mark, redrawn in code from the owner's
/// uploaded logo (teal shield, S road). Same geometry as the
/// Android adaptive-icon vector drawable.
class SdLogo extends StatelessWidget {
  final double size;
  final double reveal; // 0..1 stroke reveal for the splash intro
  const SdLogo({super.key, this.size = 64, this.reveal = 1});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _LogoPainter(reveal)),
      );
}

class _LogoPainter extends CustomPainter {
  final double reveal;
  _LogoPainter(this.reveal);

  Path _shield(Size s) {
    final k = s.width / 108;
    return Path()
      ..moveTo(54 * k, 14 * k)
      ..cubicTo(66 * k, 20 * k, 78 * k, 23 * k, 88 * k, 24 * k)
      ..cubicTo(88 * k, 52 * k, 76 * k, 76 * k, 54 * k, 94 * k)
      ..cubicTo(32 * k, 76 * k, 20 * k, 52 * k, 20 * k, 24 * k)
      ..cubicTo(30 * k, 23 * k, 42 * k, 20 * k, 54 * k, 14 * k)
      ..close();
  }

  Path _s(Size s) {
    final k = s.width / 108;
    return Path()
      ..moveTo(72 * k, 40 * k)
      ..lineTo(44 * k, 40 * k)
      ..arcToPoint(Offset(52 * k, 56 * k),
          radius: Radius.circular(8 * k), clockwise: false)
      ..lineTo(60 * k, 56 * k)
      ..arcToPoint(Offset(52 * k, 72 * k),
          radius: Radius.circular(8 * k), clockwise: true)
      ..lineTo(36 * k, 72 * k);
  }

  void _draw(Canvas c, Path p, Paint paint, double t) {
    if (t >= 1) {
      c.drawPath(p, paint);
      return;
    }
    for (final m in p.computeMetrics()) {
      c.drawPath(m.extractPath(0, m.length * t.clamp(0, 1)), paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 108;
    final shieldPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7 * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF2DD4BF), Color(0xFF2563EB)],
      ).createShader(Offset.zero & size);
    final sPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7 * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF2DD4BF);
    _draw(canvas, _shield(size), shieldPaint, reveal);
    _draw(canvas, _s(size), sPaint,
        ((reveal - 0.35) / 0.65).clamp(0.0, 1.0));
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.reveal != reveal;
}
