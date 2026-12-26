// confirm_delete.dart
// پشتڕاستکردنەوەی سڕینەوە: بەڕێوەبەر دەبێت وشەی «سڕینەوە» بنووسێت (گەڕانەوەی نییە)
import 'package:flutter/material.dart';

Future<bool> confirmDelete(BuildContext context, {required String title, required String body}) async {
  final c = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setD) => AlertDialog(
        title: Row(children: [const Icon(Icons.delete_forever, color: Colors.red), const SizedBox(width: 6), Expanded(child: Text(title))]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(body),
            const SizedBox(height: 8),
            const Text('⚠️ ئەم کارە گەڕانەوەی نییە.', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            TextField(
              controller: c,
              onChanged: (_) => setD(() {}),
              decoration: const InputDecoration(labelText: 'بۆ دڵنیابوون بنووسە: سڕینەوە', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('پاشگەزبوونەوە')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: c.text.trim() == 'سڕینەوە' ? () => Navigator.pop(dialogContext, true) : null,
            child: const Text('سڕینەوە', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    ),
  );
  c.dispose();
  return ok == true;
}
