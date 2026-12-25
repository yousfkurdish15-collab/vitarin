import 'package:flutter/material.dart';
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

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  // لە کاتی پیشاندانی سپلاشدا دەپشکنێت ئایا بەکارهێنەر پێشتر چووبووە ژوورەوە
  Future<void> _start() async {
    final results = await Future.wait([
      FirebaseService.restoreSession(),
      Future.delayed(const Duration(seconds: 5)), // بەپێی بەڵگەنامە: لوگۆ نزیکەی ٥ چرکە
    ]);
    if (!mounted) return;
    final AuthOutcome? session = results[0] as AuthOutcome?;

    Widget next = const HomeScreen();
    if (session?.result == AuthResult.manager) {
      next = const ManagerDashboardScreen();
    } else if (session?.result == AuthResult.staff && session?.account != null) {
      next = StaffDashboardScreen(account: session!.account!);
    } else if (session?.result == AuthResult.ok && session?.account != null) {
      next = PatientDashboardScreen(account: session!.account!);
    }
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => next));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/splash_bg.png',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => const SizedBox(),
            ),
          ),
          const Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Center(
              child: CircularProgressIndicator(color: Color(0xFF2C7A7B)),
            ),
          ),
        ],
      ),
    );
  }
}
