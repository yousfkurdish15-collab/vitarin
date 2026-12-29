import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'main.dart';
import 'firebase_service.dart';
import 'patient_dashboard_screen.dart';
import 'manager_dashboard_screen.dart';
import 'staff_dashboard_screen.dart';
import 'staff_pending_screen.dart';
import 'app_update.dart';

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
    // ئەگەر ئەپ بە لینکی پشتڕاستکردنەوەی ئیمەیڵ کرایەوە
    final verified = await FirebaseService.handleEmailVerificationLink();
    if (verified != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppLocalization.get(verified ? 'email_verified_ok' : 'email_verify_failed')),
        backgroundColor: verified ? Colors.green : Colors.red,
        duration: const Duration(seconds: 6),
      ));
    }
    final results = await Future.wait([
      FirebaseService.restoreSession(),
      Future.delayed(const Duration(milliseconds: 1800)), // پەڕەی سەرەتا (کورتکرایەوە)
    ]);
    if (!mounted) return;
    await checkApkUpdate(context); // ئەندرۆید: «وەشانی نوێ هەیە»
    if (!mounted) return;
    final AuthOutcome? session = results[0] as AuthOutcome?;

    Widget next = const HomeScreen();
    if (session?.result == AuthResult.manager) {
      next = const ManagerDashboardScreen();
    } else if (session?.result == AuthResult.staff &&
        session?.account != null) {
      next = StaffDashboardScreen(account: session!.account!);
    } else if (session?.result == AuthResult.staffPending && session?.account != null) {
      next = StaffPendingScreen(uid: session!.account!.uid, name: session.account!.name);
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

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(
      height: 22,
    ); // بۆشایی یەکسان لە نێوان گەڵاکان، ناوەکە و نووسینەکە
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _SplashScene()),
          Align(
            alignment: const Alignment(0, -0.22),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: 1),
              duration: const Duration(milliseconds: 1),
              curve: Curves.easeOutBack,
              builder: (context, v, child) => Opacity(
                opacity: v.clamp(0.0, 1.0),
                child: Transform.scale(scale: 0.7 + 0.3 * v, child: child),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // گەڵاکان بە جوڵەی 3D و لێدانێک وەک دڵ
                  AnimatedBuilder(
                    animation: _logo,
                    builder: (context, child) {
                      final t = _logo.value;
                      final beat = t < 0.3
                          ? math.sin(t / 0.3 * math.pi) * 0.05
                          : 0.0;
                      final tilt = math.sin(t * 2 * math.pi) * 0.22;
                      return Transform(
                        alignment: Alignment.bottomCenter,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0015)
                          ..rotateY(tilt)
                          ..scaleByDouble(1 + beat, 1 + beat, 1, 1),
                        child: child,
                      );
                    },
                    child: Image.asset(
                      'assets/images/logo_leaves.png',
                      width: 150,
                    ),
                  ),
                  gap,
                  Image.asset('assets/images/logo_word.png', width: 175),
                  gap,
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0E5A5E), Color(0xFF16807F)],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0E5A5E)
                              .withValues(alpha: 0.35),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Text(
                      AppLocalization.get('splash_tagline'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// باکگراوندی جوڵاوی پەڕەی سەرەتا: ڕووناکی لە ناوەڕاست، شەپۆلی سەوز لە گۆشەکان،
// نیشانەی + کە دەلەرنەوە، و هێڵی لێدانی دڵ لەگەڵ دڵێک لە ناوەڕاست.
class _SplashScene extends StatefulWidget {
  const _SplashScene();
  @override
  State<_SplashScene> createState() => _SplashSceneState();
}

class _SplashSceneState extends State<_SplashScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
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
      builder: (context, _) =>
          CustomPaint(painter: _ScenePainter(_c.value), size: Size.infinite),
    ),
  );
}

class _ScenePainter extends CustomPainter {
  final double t; // 0..1 بۆ هەر خولێکی ٦ چرکەیی
  _ScenePainter(this.t);

  static const _teal = Color(0xFF0F6B70);
  static const _tealMid = Color(0xFF2A9FA1);
  static const _glow = Color(0xFF7FF3F0);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final a = t * 2 * math.pi;
    final center = Offset(w / 2, h * 0.42);

    // ١. باکگراوند: ڕووناکیی ناوەڕاست کە هەناسە دەدات
    final breathe = 0.92 + 0.08 * math.sin(a);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader =
            RadialGradient(
              colors: const [
                Color(0xFFF4FFFE),
                Color(0xFFBFEDEC),
                _tealMid,
                _teal,
              ],
              stops: [0.0, 0.38 * breathe, 0.78, 1.0],
            ).createShader(
              Rect.fromCircle(center: center, radius: math.max(w, h) * 0.75),
            ),
    );

    // ٢. شەپۆلەکانی گۆشە (سەرەوەی چەپ و خوارەوەی ڕاست)
    for (var i = 0; i < 3; i++) {
      final shift = math.sin(a + i * 0.9) * 10;
      final op = 0.55 - i * 0.14;
      // سەرەوەی چەپ
      final top = Path()
        ..moveTo(0, h * (0.20 + i * 0.05) + shift)
        ..quadraticBezierTo(
          w * 0.10,
          h * (0.04 + i * 0.03),
          w * (0.62 + i * 0.12) + shift,
          0,
        )
        ..lineTo(0, 0)
        ..close();
      canvas.drawPath(top, Paint()..color = _teal.withValues(alpha: op));
      // خوارەوەی ڕاست
      final bottom = Path()
        ..moveTo(w, h * (0.80 - i * 0.05) - shift)
        ..quadraticBezierTo(
          w * 0.90,
          h * (0.96 - i * 0.03),
          w * (0.38 - i * 0.12) - shift,
          h,
        )
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(bottom, Paint()..color = _teal.withValues(alpha: op));
    }
    // هێڵی ڕووناکی تەنیشت شەپۆلەکان
    final edge = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.30 + math.sin(a) * 8)
        ..quadraticBezierTo(w * 0.14, h * 0.08, w * 0.95 + math.sin(a) * 8, 0),
      edge,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w, h * 0.70 - math.sin(a) * 8)
        ..quadraticBezierTo(w * 0.86, h * 0.92, w * 0.05 - math.sin(a) * 8, h),
      edge,
    );

    // ٣. نیشانەی + کە بە هێواشی دەلەرنەوە و ڕووناک و کاڵ دەبنەوە
    const crosses = [
      [0.78, 0.05, 30.0, 0.0],
      [0.88, 0.13, 40.0, 1.3],
      [0.10, 0.25, 34.0, 2.1],
      [0.84, 0.36, 22.0, 3.4],
      [0.16, 0.62, 20.0, 4.2],
      [0.90, 0.58, 18.0, 5.0],
    ];
    for (final c in crosses) {
      final ph = a + c[3];
      final pos = Offset(w * c[0], h * c[1] + math.sin(ph) * 8);
      final s = c[2] * (0.95 + 0.05 * math.sin(ph * 2));
      _cross(
        canvas,
        pos,
        s,
        const Color(0xFF7FD8C8).withValues(alpha: 0.45 + 0.25 * math.sin(ph)),
      );
    }

    // ٤. هێڵی لێدانی دڵ بە دڵێک لە ناوەڕاست
    _ecg(canvas, size);
  }

  void _cross(Canvas canvas, Offset c, double s, Color color) {
    final p = Paint()..color = color;
    final r = Radius.circular(s * 0.12);
    final bar = s * 0.34;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: s, height: bar),
        r,
      ),
      p,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: bar, height: s),
        r,
      ),
      p,
    );
  }

  // شێوەی یەک لێدانی دڵ (0..1 → بەرزی، -1 = بەرزترین)
  double _spike(double x) {
    if (x < 0.30 || x > 0.70) return 0;
    if (x < 0.40) return -0.12 * math.sin((x - 0.30) / 0.10 * math.pi);
    if (x < 0.46) return 0.20 * ((x - 0.40) / 0.06);
    if (x < 0.52) return 0.20 - 1.20 * ((x - 0.46) / 0.06);
    if (x < 0.58) return -1.0 + 1.35 * ((x - 0.52) / 0.06);
    if (x < 0.62) return 0.35 - 0.35 * ((x - 0.58) / 0.04);
    return -0.15 * math.sin((x - 0.62) / 0.08 * math.pi);
  }

  void _ecg(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final y0 = h * 0.76;
    const amp = 46.0;
    final heartW = 64.0;
    final cx = w / 2;
    final leftEnd = cx - heartW / 2 - 6, rightStart = cx + heartW / 2 + 6;

    // هێڵی بنەڕەت: لێدانێک لە هەر لایەک
    final path = Path()..moveTo(0, y0);
    void segment(double from, double to) {
      for (double x = from; x <= to; x += 2) {
        final local = (x - from) / (to - from);
        path.lineTo(x, y0 + _spike(local) * amp);
      }
    }

    segment(0, leftEnd);
    // دڵ
    final hy = y0 - 6;
    path
      ..moveTo(leftEnd, y0)
      ..lineTo(cx - heartW / 2, hy)
      ..cubicTo(cx - heartW * 0.62, hy - 34, cx - 6, hy - 40, cx, hy - 16)
      ..cubicTo(
        cx + 6,
        hy - 40,
        cx + heartW * 0.62,
        hy - 34,
        cx + heartW / 2,
        hy,
      )
      ..lineTo(cx, hy + 26)
      ..lineTo(cx - heartW / 2, hy)
      ..moveTo(cx + heartW / 2, hy)
      ..lineTo(rightStart, y0);
    final right = Path()..moveTo(rightStart, y0);
    for (double x = rightStart; x <= w; x += 2) {
      final local = (x - rightStart) / (w - rightStart);
      right.lineTo(x, y0 + _spike(local) * amp);
    }
    path.addPath(right, Offset.zero);

    // ڕووناکیی دەوروبەر + هێڵی سپی
    final pulse = 0.6 + 0.4 * math.sin(t * 4 * math.pi);
    canvas.drawPath(
      path,
      Paint()
        ..color = _glow.withValues(alpha: 0.55 * pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );

    // خاڵێکی ڕووناک کە بە درێژایی هێڵەکە دەڕوات
    for (final metric in path.computeMetrics()) {
      final pos = metric
          .getTangentForOffset(metric.length * ((t * 2) % 1.0))
          ?.position;
      if (pos != null) {
        canvas.drawCircle(
          pos,
          9,
          Paint()
            ..color = _glow.withValues(alpha: 0.8)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
        canvas.drawCircle(pos, 3, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.t != t;
}
