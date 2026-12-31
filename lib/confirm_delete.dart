// confirm_delete.dart
// سەتڵ (تەنها بۆ بەڕێوەبەر): دوو هەڵبژاردە — «بۆ ئەرشیف» هەڵیدەگرێت، «سڕینەوە» بە تەواوی دەیسڕێتەوە.
import 'package:flutter/material.dart';
import 'ui_theme.dart';
import 'tr.dart';

enum TrashChoice { archive, delete }

// null = پاشگەزبوونەوە. canArchive = false کاتێک شتەکە پێشتر لە ئەرشیفدایە.
Future<TrashChoice?> askTrash(BuildContext context, {required String title, required String deleteInfo, bool canArchive = true}) {
  Widget option(BuildContext c, TrashChoice choice, IconData icon, Color color, String label, String info) => Card(
        color: color.withValues(alpha: 0.08),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: color.withValues(alpha: 0.5))),
        child: ListTile(
          leading: Icon(icon, color: color, size: 30),
          title: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          subtitle: Text(info),
          onTap: () => Navigator.pop(c, choice),
        ),
      );

  return showDialog<TrashChoice>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canArchive) ...[
              option(c, TrashChoice.archive, Icons.archive, VC.teal, tr('بۆ ئەرشیف'), tr('هەڵدەگیرێت و هیچی ناسڕێتەوە. دەتوانیت دواتر بیگەڕێنیتەوە.')),
              const SizedBox(height: 8),
            ],
            option(c, TrashChoice.delete, Icons.delete_forever, VC.red, tr('سڕینەوە'), '$deleteInfo\n${tr('⚠️ ئەم کارە گەڕانەوەی نییە.')}'),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('پاشگەزبوونەوە')))],
    ),
  );
}
