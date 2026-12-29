// app_update.dart
// تەنها ئەپی ئەندرۆید (APK): لە کاتی کردنەوە دەپشکنێت ئایا وەشانی نوێ لەسەر ماڵپەڕەکە هەیە.
// ژمارەی وەشانی ئەم ئەپە لە کاتی دروستکردن دادەنرێت (--dart-define=APK_BUILD=…).
// ئەپی ماڵپەڕ خۆی نوێ دەبێتەوە، بۆیە ئەمە لەوێ کار ناکات.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'tr.dart';

const int kApkBuild = int.fromEnvironment('APK_BUILD', defaultValue: 0);
const String kSiteUrl = 'https://yousfkurdish15-collab.github.io/vitarin/';

Future<void> checkApkUpdate(BuildContext context) async {
  if (kIsWeb || kApkBuild == 0 || defaultTargetPlatform != TargetPlatform.android) return;
  int latest = 0;
  try {
    final r = await http
        .get(Uri.parse('${kSiteUrl}apk-version.json?t=${DateTime.now().millisecondsSinceEpoch}'))
        .timeout(const Duration(seconds: 4));
    if (r.statusCode == 200) latest = ((jsonDecode(r.body) as Map)['build'] as num?)?.toInt() ?? 0;
  } catch (_) {
    return; // ئینتەرنێت نییە یان هەڵە: بێ دەنگ
  }
  if (latest <= kApkBuild || !context.mounted) return;
  await showDialog(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.system_update, color: Color(0xFF2C7A7B), size: 52),
      title: Text(tr('وەشانی نوێ هەیە')),
      content: Text(
        tr('وەشانێکی نوێی ڤیتارین ئامادەیە. «دابەزاندن» لێبدە، پاشان فایلەکە بکەرەوە و Install (یان Update) لێبدە. داتاکانت نافەوتێن.'),
        textAlign: TextAlign.center,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('دواتر'))),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
          icon: const Icon(Icons.download, color: Colors.white),
          label: Text(tr('دابەزاندن'), style: const TextStyle(color: Colors.white)),
          onPressed: () {
            Navigator.pop(c);
            launchUrl(Uri.parse('${kSiteUrl}vitarin.apk'), mode: LaunchMode.externalApplication);
          },
        ),
      ],
    ),
  );
}
