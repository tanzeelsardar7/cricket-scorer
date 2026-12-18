import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'home_page.dart';

/// Same colour, logo and size as the native Android splash (132dp, #04290C),
/// so the hand-over is seamless. Then a short animation (under 1 second).
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with SingleTickerProviderStateMixin {
  static const double _logo = 132;
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  // starts at exactly the native size, gentle pulse, back to 1.0
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.08).chain(CurveTween(curve: Curves.easeOut)), weight: 50),
    TweenSequenceItem(tween: Tween(begin: 1.08, end: 1.0).chain(CurveTween(curve: Curves.easeIn)), weight: 50),
  ]).animate(_c);
  late final Animation<double> _text = CurvedAnimation(parent: _c, curve: const Interval(0.25, 0.9));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FlutterNativeSplash.remove();
      if (mounted) _c.forward();
    });
    _c.addStatusListener((st) {
      if (st != AnimationStatus.completed || !mounted) return;
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 200),
          pageBuilder: (_, __, ___) => const HomePage(),
          transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
        ),
      );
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
      backgroundColor: const Color(0xFF04290C),
      body: LayoutBuilder(
        builder: (context, box) => Stack(children: [
          Center(
            child: ScaleTransition(
              scale: _scale,
              child: Image.asset('assets/splash_logo.png', width: _logo, height: _logo),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: box.maxHeight / 2 + _logo / 2 + 20,
            child: FadeTransition(
              opacity: _text,
              child: const Center(
                child: Text('Cricket Scorer',
                    style: TextStyle(
                        color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: 1)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
