import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'medical_background.dart';
import 'main.dart';
import 'firebase_service.dart';
import 'patient_dashboard_screen.dart';
import 'manager_dashboard_screen.dart';
import 'staff_dashboard_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  // جوڵەی لۆگۆ: دەرکەوتن و هەڵئاوسانێکی نەرم وەک لێدانی دڵ
  late final AnimationController _logo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _logo.dispose();
    super.dispose();
  }

  // لە کاتی پیشاندانی سپلاشدا دەپشکنێت ئایا بەکارهێنەر پێشتر چووبووە ژوورەوە
  Future<void> _start() async {
    final results = await Future.wait([
      FirebaseService.restoreSession(),
      Future.delayed(const Duration(seconds: 4)), // پەڕەی سەرەتا چەند چرکەیەک
    ]);
    if (!mounted) return;
    final AuthOutcome? session = results[0] as AuthOutcome?;

    Widget next = const HomeScreen();
    if (session?.result == AuthResult.manager) {
      next = const ManagerDashboardScreen();
    } else if (session?.result == AuthResult.staff &&
        session?.account != null) {
      next = StaffDashboardScreen(account: session!.account!);
    } else if (session?.result == AuthResult.ok && session?.account != null) {
      next = PatientDashboardScreen(account: session!.account!);
    }
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 700),
        pageBuilder: (_, __, ___) => next,
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  // شێوەی پەڕەی سەرەتا: 1 تا 4. بۆ بینینی پێشوەختە: لینکەکە + ?s=2
  static int get _style {
    final v = int.tryParse(Uri.base.queryParameters['s'] ?? '');
    return (v != null && v >= 1 && v <= 4) ? v : kSplashStyle;
  }

  @override
  Widget build(BuildContext context) {
    final style = _style;
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: _SplashBackground(style: style)),
          Center(
            child: AnimatedBuilder(
              animation: _logo,
              builder: (context, child) {
                final t = _logo.value;
                // لێدانێک وەک دڵ لە سەرەتای هەر خولێک، و لارییەکی 3D ی نەرم
                final beat = t < 0.3 ? math.sin(t / 0.3 * math.pi) * 0.05 : 0.0;
                final tilt = math.sin(t * 2 * math.pi) * 0.22;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0015)
                    ..rotateY(tilt)
                    ..scaleByDouble(1 + beat, 1 + beat, 1, 1),
                  child: child,
                );
              },
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1200),
                curve: Curves.easeOutBack,
                builder: (context, v, child) => Opacity(
                  opacity: v.clamp(0.0, 1.0),
                  child: Transform.scale(scale: 0.6 + 0.4 * v, child: child),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 230,
                      height: 230,
                      child: Image.asset(
                        'assets/images/logo_clear.png',
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stack) => const Icon(
                          Icons.local_hospital,
                          size: 90,
                          color: Color(0xFF2C7A7B),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      AppLocalization.get('splash_tagline'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF1D5C5D),
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Positioned(
            bottom: 48,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  color: Color(0xFF2C7A7B),
                  strokeWidth: 2.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// شێوەی هەڵبژێردراو (دوای ئەوەی خاوەن یەکێکی هەڵبژارد لێرە دەگۆڕدرێت)
const int kSplashStyle = 1;

class _SplashBackground extends StatelessWidget {
  final int style;
  const _SplashBackground({required this.style});

  @override
  Widget build(BuildContext context) {
    switch (style) {
      case 2: // نەعنایی نەرم + ڕووناکییەک لە پشت لۆگۆ
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, Color(0xFFE3F6F1), Color(0xFFC9EDE4)],
            ),
          ),
          child: Stack(
            children: [
              Center(
                child: Container(
                  width: 420,
                  height: 420,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [Color(0x88FFFFFF), Color(0x00FFFFFF)],
                    ),
                  ),
                ),
              ),
              const Positioned.fill(child: MedicalBackground(count: 24)),
            ],
          ),
        );
      case 3: // سپی + هێڵی لێدانی دڵ (ECG) کە دەجوڵێت
        return Container(
          color: const Color(0xFFFAFCFC),
          child: const Stack(
            children: [
              Positioned.fill(child: MedicalBackground(count: 14)),
              Positioned.fill(child: _HeartbeatLine()),
            ],
          ),
        );
      case 4: // شینی ئاسمانی و سەوزی کاڵ + بازنەی ڕووناکی نەرم کە دەجوڵێن
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE8F8F5), Color(0xFFD4EEF6), Color(0xFFE6F4EA)],
            ),
          ),
          child: const Stack(
            children: [
              Positioned.fill(child: _SoftBubbles()),
              Positioned.fill(child: MedicalBackground(count: 18)),
            ],
          ),
        );
      default: // 1: سپیی پاک + ئایکۆنی تەندروستی
        return Container(
          color: const Color(0xFFF8FBFB),
          child: const MedicalBackground(count: 26),
        );
    }
  }
}

// هێڵی لێدانی دڵ کە لە چەپەوە بۆ ڕاست دەڕوات، لە پشت لۆگۆوە
class _HeartbeatLine extends StatefulWidget {
  const _HeartbeatLine();
  @override
  State<_HeartbeatLine> createState() => _HeartbeatLineState();
}

class _HeartbeatLineState extends State<_HeartbeatLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) => CustomPaint(painter: _EcgPainter(_c.value)),
    ),
  );
}

class _EcgPainter extends CustomPainter {
  final double t;
  _EcgPainter(this.t);

  // شێوەی یەک لێدان (0..1 → بەرزی)
  double _beat(double x) {
    if (x < 0.40 || x > 0.62) return 0;
    if (x < 0.45) return -0.15 * math.sin((x - 0.40) / 0.05 * math.pi);
    if (x < 0.49) return 0.25 * ((x - 0.45) / 0.04);
    if (x < 0.52) return 0.25 - 1.25 * ((x - 0.49) / 0.03);
    if (x < 0.55) return -1.0 + 1.25 * ((x - 0.52) / 0.03);
    if (x < 0.57) return 0.25 - 0.25 * ((x - 0.55) / 0.02);
    return 0.2 * math.sin((x - 0.57) / 0.05 * math.pi);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height * 0.76;
    final amp = 70.0;
    final head = t * size.width * 1.3; // سەری هێڵەکە
    final tail = 260.0; // درێژیی بەشە ڕووناکەکە
    const step = 2.0;
    Offset? prev;
    for (
      double x = math.max(0, head - tail);
      x <= math.min(size.width, head);
      x += step
    ) {
      final local = (x / size.width * 2) % 1.0; // دوو لێدان لە پانیی شاشەکەدا
      final y = midY + _beat(local) * amp;
      final p = Offset(x, y);
      if (prev != null) {
        final fade = 1 - (head - x) / tail;
        canvas.drawLine(
          prev,
          p,
          Paint()
            ..color = const Color(0xFF2C7A7B).withValues(alpha: 0.45 * fade)
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      }
      prev = p;
    }
  }

  @override
  bool shouldRepaint(_EcgPainter old) => old.t != t;
}

// بازنەی گەورەی ڕووناکی نەرم کە بە هێواشی دەجوڵێن
class _SoftBubbles extends StatefulWidget {
  const _SoftBubbles();
  @override
  State<_SoftBubbles> createState() => _SoftBubblesState();
}

class _SoftBubblesState extends State<_SoftBubbles>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();

  static const _colors = [
    Color(0x5546C2B4),
    Color(0x4459B8E0),
    Color(0x4488D498),
    Color(0x3346C2B4),
  ];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: LayoutBuilder(
      builder: (context, box) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final a = _c.value * 2 * math.pi;
          final w = box.maxWidth, h = box.maxHeight;
          return Stack(
            children: [
              for (var i = 0; i < 4; i++)
                Positioned(
                  left:
                      w * (0.2 + 0.6 * ((i * 0.37) % 1)) +
                      math.sin(a + i) * 60 -
                      150,
                  top:
                      h * (0.15 + 0.7 * ((i * 0.53) % 1)) +
                      math.cos(a + i * 1.7) * 60 -
                      150,
                  child: Container(
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [_colors[i], _colors[i].withValues(alpha: 0)],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
