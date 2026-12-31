// manager_delete.dart
// دوگمەی سڕینەوەی گشتی بۆ بەڕێوەبەر (بڕیاری خاوەن: دەسەڵاتی سڕینەوەی هەموو شتێکی هەبێت).
// ئادمین نایبینێت. هەر سڕینەوەیەک لە تۆماری کردارەکانی بەڕێوەبەر دەنووسرێت.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'ui_theme.dart';

import 'admin_service.dart';
import 'firebase_service.dart';
import 'manager_edit.dart';
import 'tr.dart';

// تەنها کاتێک بەڕێوەبەر چووەتە ژوورەوە (نەک ئادمین، ستاف، دکتۆر یان نەخۆش)
class ManagerSession {
  static bool on = false;
  static bool get canDelete => on && !AdminMode.isAdmin;
}

Future<bool> confirmManagerDelete(BuildContext context, String label) async =>
    await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(tr('سڕینەوە')),
        content: Text('$label\n\n${tr('⚠️ ئەم کارە گەڕانەوەی نییە.')}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: VC.red),
            onPressed: () => Navigator.pop(dc, true),
            child: Text(tr('سڕینەوە'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    ) ??
    false;

Future<bool> managerDelete(BuildContext context, DocumentReference ref, {required String what, required String label, bool log = true}) async {
  if (!await confirmManagerDelete(context, label)) return false;
  try {
    await ref.delete();
    if (log) await FirebaseService.audit('سڕینەوەی $what', label, targetId: ref.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('سڕایەوە ✓')), backgroundColor: VC.green));
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: VC.red));
    }
    return false;
  }
}

class ManagerDeleteButton extends StatelessWidget {
  final DocumentReference ref;
  final String what; // جۆر (بۆ تۆمار)، کوردی
  final String label; // ناونیشانی ئەو شتە
  final VoidCallback? onDone;
  final bool log;
  final bool edit; // دوگمەی دەستکاریش (بەڕێوەبەر)
  const ManagerDeleteButton({super.key, required this.ref, required this.what, required this.label, this.onDone, this.log = true, this.edit = true});

  @override
  Widget build(BuildContext context) {
    if (!ManagerSession.canDelete) return const SizedBox.shrink();
    final del = IconButton(
      icon: const Icon(Icons.delete_forever, color: VC.red),
      tooltip: tr('سڕینەوە'),
      onPressed: () async {
        if (await managerDelete(context, ref, what: what, label: label, log: log)) onDone?.call();
      },
    );
    if (!edit) return del;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      ManagerEditButton(ref: ref as DocumentReference<Map<String, dynamic>>, what: what, onDone: onDone),
      del,
    ]);
  }
}
