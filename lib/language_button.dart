// language_button.dart
// دوگمەی گۆڕینی زمان بۆ ستاف و بەڕێوەبەر (لە AppBar). زمانەکە بیر دەمێنێت.
import 'package:flutter/material.dart';
import 'main.dart';

class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.language),
      tooltip: 'زمان / اللغة / Language',
      initialValue: AppLocalization.currentLang,
      onSelected: (lang) => AppLocalization.currentLang = lang,
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'ku', child: Text('کوردی (Kurdish)')),
        PopupMenuItem(value: 'ar', child: Text('العربية (Arabic)')),
        PopupMenuItem(value: 'en', child: Text('English')),
      ],
    );
  }
}
