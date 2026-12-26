import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'app_store.dart';
import 'firebase_service.dart';
import 'tr.dart';

// دەسەڵاتەکانی ستاف/ئەدمین — لە Firestore (adminPermissions/{uid}) هەڵدەگیرێن
// و هەر گۆڕانکارییەک لە auditLogs تۆمار دەکرێت.
class AdminPermissionsScreen extends StatefulWidget {
  final String staffUid;
  final String adminName;

  AdminPermissionsScreen({super.key, required this.staffUid, required this.adminName});

  @override
  State<AdminPermissionsScreen> createState() => _AdminPermissionsScreenState();
}

class _AdminPermissionsScreenState extends State<AdminPermissionsScreen> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _stream =
      FirebaseService.streamPermissions(widget.staffUid);
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _codeStream =
      FirebaseService.streamAdminCode(widget.staffUid);

  // کۆدی چوونەژوورەوەی ئادمین (جیاواز لە کۆدی بەڕێوەبەر)
  void _editCode(String current) {
    final controller = TextEditingController(text: current);
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('کۆدی ئادمین: {0}', [widget.adminName])),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('لانیکەم ٦ ژمارە. کاتێک دەیگۆڕیت، ئادمین لە ئەپ دەردەچێت و دەبێت بە کۆدە نوێیەکە بچێتەوە ژوورەوە.'),
                style: TextStyle(color: Colors.grey, fontSize: 13)),
            SizedBox(height: 10),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: tr('کۆد'), border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF2C7A7B)),
            onPressed: () async {
              final code = AppStore.normalizeDigits(controller.text.trim());
              if (!RegExp(r'^[0-9]{6,12}$').hasMatch(code)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(tr('کۆد دەبێت ٦ تا ١٢ ژمارە بێت')), backgroundColor: Colors.orange),
                );
                return;
              }
              Navigator.pop(dialogContext);
              try {
                await FirebaseService.setAdminCode(widget.staffUid, widget.adminName, code);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(tr('کۆدی ئادمین پاشەکەوت کرا ✓')), backgroundColor: Colors.green),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
              }
            },
            child: Text(tr('پاشەکەوتکردن'), style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // کلیل ← (ناونیشان، وەسف بۆ تۆمار)
  // دەسەڵاتەکانی canViewArchive و canViewRegistrations لە یاساکانی Firestore جێبەجێ دەکرێن
  // و تەنها بۆ ستافی ڕۆڵی «ئادمین» کاریگەرییان هەیە.
  static Map<String, List<String>> get _sensitive => {
    'canViewArchive': [tr('بینینی ئەرشیفی نەخۆشەکان (تا ٣ ساڵ)'), tr('بینینی ئەرشیف')],
    'canViewRegistrations': [tr('بینینی داواکارییەکانی تۆمارکردن (ناو، شوێن، تەمەن، مۆبایل)'), tr('بینینی تۆمارکردن')],
    'canModifyPrescriptions': [tr('دەستکاری کردنی نووسراوەی دەرمان'), tr('نووسراوەی دەرمان')],
    'canModifyLabResults': [tr('دەستکاری کردنی ئەنجامی تاقیگە'), tr('ئەنجامی تاقیگە')],
    'canViewStaffProfit': [tr('بینینی ڕێژەی قازانجی ستاف'), tr('بینینی قازانجی ستاف')],
    'canViewSecretLabPrices': [tr('بینینی نرخە نهێنییەکانی تاقیگە'), tr('نرخە نهێنییەکان')],
    'canModifyFinancials': [tr('دەستکاری کردنی زانیارییە ژمێریارییەکان'), tr('ژمێریاری')],
  };

  Future<void> _toggle(String field, bool value) async {
    try {
      await FirebaseService.setPermission(
        uid: widget.staffUid,
        staffName: widget.adminName,
        field: field,
        value: value,
        details: 'دەسەڵاتی ${_sensitive[field]![1]} گۆڕدرا بۆ: $value',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF2C7A7B),
        title: Text(tr('دەسەڵاتەکانی: {0}', [widget.adminName])),
        centerTitle: true,
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text(tr('هەڵە: {0}', [snapshot.error]), style: const TextStyle(color: Colors.red)));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF2C7A7B)));
          }
          final data = snapshot.data!.data() ?? {};

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: _codeStream,
                builder: (context, codeSnap) {
                  final code = (codeSnap.data?.data()?['code'] ?? '').toString();
                  return Card(
                    color: const Color(0xFFE6FFFA),
                    child: ListTile(
                      leading: const Icon(Icons.key, color: Color(0xFF2C7A7B)),
                      title: Text(tr('کۆدی چوونەژوورەوەی ئادمین'), style: TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(code.isEmpty
                          ? tr('هێشتا دانەنراوە — بەبێ کۆد ئادمین ناتوانێت بچێتە ژوورەوە')
                          : tr('کۆد: {0}', [code])),
                      trailing: const Icon(Icons.edit, color: Color(0xFF2C7A7B)),
                      onTap: () => _editCode(code),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              Text(
                tr('زانیارییە سەرەتاییەکان (بە شێوەی بنەڕەتی کراونەتەوە):'),
                style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2C7A7B), fontSize: 16),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                title: Text(tr('بینینی ناوی سیانی، شوێن، تەمەن و مۆبایل')),
                subtitle: Text(tr('دەسەڵاتی کارە ڕۆژانەکان - هەمیشە کارایە')),
                value: true,
                onChanged: null,
              ),
              const Divider(height: 30),
              Text(
                tr('بەشە هەستیار و قەدەغەکراوەکان (تەنها بە دەسەڵاتی بەڕێوەبەر چالاک دەبن):'),
                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.redAccent, fontSize: 16),
              ),
              const SizedBox(height: 8),
              for (final entry in _sensitive.entries)
                SwitchListTile(
                  title: Text(entry.value[0]),
                  value: data[entry.key] == true,
                  onChanged: (val) => _toggle(entry.key, val),
                ),
            ],
          );
        },
      ),
    );
  }
}
