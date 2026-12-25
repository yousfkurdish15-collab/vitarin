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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1D5C5D), Color(0xFF2C7A7B), Color(0xFF3FA3A0)],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: MedicalBackground(light: false, count: 26),
            ),
            Center(
              child: AnimatedBuilder(
                animation: _logo,
                builder: (context, child) {
                  final t = _logo.value;
                  // دوو لێدان لە هەر خولێکدا (وەک دڵ)، پاشان پشوو
                  final beat = t < 0.3
                      ? math.sin(t / 0.3 * math.pi) * 0.06
                      : 0.0;
                  final tilt = math.sin(t * 2 * math.pi) * 0.18;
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
                      Container(
                        width: 170,
                        height: 170,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 30,
                              offset: const Offset(0, 14),
                            ),
                            BoxShadow(
                              color: Colors.white.withValues(alpha: 0.35),
                              blurRadius: 40,
                              spreadRadius: 6,
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(14),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/images/logo.png',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stack) => const Icon(
                              Icons.local_hospital,
                              size: 80,
                              color: Color(0xFF2C7A7B),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        AppLocalization.get('splash_tagline'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(
                              color: Colors.black26,
                              blurRadius: 8,
                              offset: Offset(0, 3),
                            ),
                          ],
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
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
