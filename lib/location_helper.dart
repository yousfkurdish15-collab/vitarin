import 'package:flutter/material.dart';
import 'ui_theme.dart';
import 'package:geolocator/geolocator.dart';
import 'main.dart';

// یەک فەنکشن بۆ وەرگرتنی GPS لە هەموو شاشەکان (پێشتر سێ جار کۆپی کرابوو و
// لە تاقیگەدا حاڵەتی "بە یەکجاری ڕەتکراوە" (deniedForever) نەپشکنرابوو و ئەپ تێکدەچوو).
// null دەگەڕێنێتەوە ئەگەر لۆکەیشن وەرنەگیرا، و پەیامی هەڵەکە خۆی پیشان دەدات.
Future<Position?> getCurrentPositionOrShowError(BuildContext context) async {
  void showError(String text) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: VC.red),
    );
  }

  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      showError(AppLocalization.get('gps_disabled_error'));
      return null;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      showError(AppLocalization.get('location_permission_forever_denied'));
      return null;
    }
    if (permission == LocationPermission.denied) {
      showError(AppLocalization.get('location_permission_denied'));
      return null;
    }

    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
  } catch (e) {
    showError('${AppLocalization.get('error_label')}: $e');
    return null;
  }
}

String formatPosition(Position p) =>
    '${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}';
