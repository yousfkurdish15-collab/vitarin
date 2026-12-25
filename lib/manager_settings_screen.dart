import 'package:flutter/material.dart';
import 'main.dart';
import 'app_store.dart';
import 'firebase_service.dart';

// ڕێکخستنەکانی بەڕێوەبەر
// گۆڕانکاری: بەشی زمان لابرا (شاشەکانی بەڕێوەبەر تەنها کوردین و گۆڕینی زمان ئاراستەکەی تێکدەدا)،
// سویچی نۆتفیکەیشن لابرا (هیچ نۆتفیکەیشنێک لە ئەپدا نییە)،
// و گۆڕینی پاسۆردی بەڕێوەبەر ئێستا لە Firebase دەگۆڕێت (پێشتر تەنها پەیامێکی پیشان دەدا).
class ManagerSettingsScreen extends StatefulWidget {
  const ManagerSettingsScreen({super.key});

  @override
  State<ManagerSettingsScreen> createState() => _ManagerSettingsScreenState();
}

class _ManagerSettingsScreenState extends State<ManagerSettingsScreen> {
  void _showMessage(String text, {Color color = Colors.green}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: color),
    );
  }

  void _changePasswordDialog() {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    bool busy = false;
    String? error;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> submit() async {
            final newPass = newController.text;
            if (!AppStore.isValidPassword(newPass)) {
              setDialogState(() => error = 'پاسۆردی نوێ دەبێت لانیکەم ٦ پیت بێت و پیت و ژمارەی تێدابێت');
              return;
            }
            if (newPass != confirmController.text) {
              setDialogState(() => error = 'پاسۆردە نوێیەکان وەک یەک نین');
              return;
            }
            setDialogState(() {
              busy = true;
              error = null;
            });
            final result = await FirebaseService.changePassword(currentController.text, newPass);
            if (!dialogContext.mounted) return;
            if (result == null) {
              Navigator.pop(dialogContext);
              _showMessage('پاسۆردی بەڕێوەبەر گۆڕدرا ✓');
            } else {
              setDialogState(() {
                busy = false;
                error = AppLocalization.get(result);
              });
            }
          }

          return AlertDialog(
            title: const Text('گۆڕینی پاسۆردی بەڕێوەبەر'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: currentController,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'پاسۆردی ئێستا', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: newController,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'پاسۆردی نوێ', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmController,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'دووبارەکردنەوەی پاسۆردی نوێ', border: OutlineInputBorder()),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(error!, style: const TextStyle(color: Colors.red)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(dialogContext),
                child: const Text('پاشگەزبوونەوە'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
                onPressed: busy ? null : submit,
                child: busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('گۆڕین', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  // سڕینەوەی ئەو فایلانەی ماوەی ٣ ساڵیان تێپەڕاندووە (فایلی نوێتر ناسڕێتەوە، یاساکانی Firestore ڕێگە نادەن)
  void _confirmPurge() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('سڕینەوەی فایلە بەسەرچووەکان'),
        content: const Text(
          'ئەو فایلی سەردان و فایلە کەسییانەی زیاتر لە ٣ ساڵە هەڵگیراون بە یەکجاری دەسڕێنەوە.\n'
          'فایلەکانی تر دەستیان لێنادرێت.\n\nئەمە ناگەڕێتەوە. بەردەوام بیت؟',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('پاشگەزبوونەوە')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(dialogContext);
              try {
                final count = await FirebaseService.purgeExpired();
                if (!mounted) return;
                _showMessage(count == 0 ? 'هیچ فایلێکی بەسەرچوو نییە' : '$count فایلی بەسەرچوو سڕایەوە');
              } catch (e) {
                if (!mounted) return;
                _showMessage('هەڵە: $e', color: Colors.red);
              }
            },
            child: const Text('سڕینەوە', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('دەرچوون لە ئەکاونت'),
        content: const Text('ئایا دڵنیایت لە دەرچوون لە ئەکاونتی بەڕێوەبەر؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('پاشگەزبوونەوە'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(dialogContext);
              await FirebaseService.signOut();
              if (!mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const HomeScreen()),
                (route) => false,
              );
            },
            child: const Text('دەرچوون', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF2C7A7B),
        title: const Text('ڕێکخستنەکانی بەڕێوەبەر'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          const Text(
            'هەژمار و سەلامەتی',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF2C7A7B)),
          ),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: const Icon(Icons.lock, color: Color(0xFF2C7A7B)),
              title: const Text('گۆڕینی پاسۆردی بەڕێوەبەر'),
              subtitle: const Text('پاسۆردی ئەکاونتی بەڕێوەبەر لە Firebase'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: _changePasswordDialog,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'هەڵگرتنی فایلەکان',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF2C7A7B)),
          ),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: const Icon(Icons.auto_delete_outlined, color: Colors.red),
              title: const Text('سڕینەوەی فایلە بەسەرچووەکان'),
              subtitle: const Text('تەنها ئەوانەی زیاتر لە ٣ ساڵە هەڵگیراون'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: _confirmPurge,
            ),
          ),
          const SizedBox(height: 30),
          ElevatedButton.icon(
            onPressed: _confirmLogout,
            icon: const Icon(Icons.logout, color: Colors.white),
            label: const Text('دەرچوون لە ئەکاونت', style: TextStyle(fontSize: 16, color: Colors.white)),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }
}
