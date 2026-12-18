import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../ui/app_theme.dart';
import '../ui/logo.dart';
import 'home_screen.dart';

/// Two-second animated intro: the shield-S logo draws itself in
/// the center of the screen with a pulsing ring and light sweep,
/// then hands over to the home dashboard. Shortened when the
/// system asks for reduced motion.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2000));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final reduce = MediaQuery.of(context).disableAnimations;
      _c.duration =
          Duration(milliseconds: reduce ? 400 : 2000);
      _c.forward().whenComplete(() {
        if (mounted) {
          Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const HomeScreen()));
        }
      });
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SdBackground(
        child: Center(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              final reveal = Curves.easeInOut.transform(
                  (t / 0.62).clamp(0.0, 1.0));
              final scale = 0.72 +
                  0.28 * Curves.easeOutBack.transform(
                      (t / 0.7).clamp(0.0, 1.0));
              final nameIn = ((t - 0.45) / 0.35).clamp(0.0, 1.0);
              final pulse = 1 + 0.05 * math.sin(t * math.pi * 4);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 230,
                    height: 230,
                    child: Stack(alignment: Alignment.center, children: [
                      Container(
                        width: 205 * pulse,
                        height: 205 * pulse,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: SdColors.teal
                                  .withOpacity(0.35 * reveal),
                              width: 1.6),
                          boxShadow: [
                            BoxShadow(
                                color: SdColors.teal
                                    .withOpacity(0.22 * reveal),
                                blurRadius: 60,
                                spreadRadius: 6),
                          ],
                        ),
                      ),
                      Transform.scale(
                        scale: scale,
                        child: SdLogo(size: 150, reveal: reveal),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 26),
                  Opacity(
                    opacity: nameIn,
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1 - nameIn)),
                      child: const Column(children: [
                        Text('SafeDrive AI',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                                color: SdColors.text)),
                        SizedBox(height: 6),
                        Text('قيادة أذكى… وصول أكثر أمانًا',
                            style: TextStyle(
                                color: SdColors.teal,
                                fontSize: 16,
                                fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 34),
                  SizedBox(
                    width: 150,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: t,
                        minHeight: 4,
                        backgroundColor: Colors.white.withOpacity(0.10),
                        color: SdColors.teal,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
