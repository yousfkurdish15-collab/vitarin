import 'package:flutter/material.dart';

import 'patient_dashboard_screen.dart';
import 'manager_dashboard_screen.dart';
import 'staff_dashboard_screen.dart';
import 'staff_pending_screen.dart';
import 'firebase_service.dart';
import 'admin_screens.dart';
import 'tr.dart';
import 'main.dart'; // بۆ سیستمی زمانەکان
import 'sms_verify.dart';
import 'app_store.dart';

// وەرگێڕانی ئەنجامی Firebase بۆ پەیامی بەکارهێنەر (لە چەند شاشەیەکدا بەکاردێت)
String authMessage(AuthOutcome outcome) {
  switch (outcome.result) {
    case AuthResult.wrongCredentials:
      return AppLocalization.get('login_failed');
    case AuthResult.phoneExists:
      return AppLocalization.get('phone_exists');
    case AuthResult.emailExists:
      return AppLocalization.get('email_exists');
    case AuthResult.cooldown:
      return '${AppLocalization.get('cooldown_error')}\n${outcome.message ?? ''}';
    case AuthResult.emailNotVerified:
      return AppLocalization.get('email_not_verified');
    case AuthResult.phoneNotVerified:
      return AppLocalization.get('phone_not_verified');
    case AuthResult.blocked:
      return AppLocalization.get('blocked_error');
    case AuthResult.notFound:
      return AppLocalization.get('not_found_error');
    case AuthResult.staffPending:
      return AppLocalization.get('staff_pending');
    case AuthResult.notManager:
      return AppLocalization.get('not_manager');
    case AuthResult.wrongAdminCode:
      return AppLocalization.get('admin_code_error');
    case AuthResult.useAdminLogin:
      return AppLocalization.get('use_admin_login');
    case AuthResult.notAdmin:
      return AppLocalization.get('not_admin');
    case AuthResult.network:
      return AppLocalization.get('network_error');
    case AuthResult.tooManyAttempts:
      return AppLocalization.get('too_many_attempts');
    case AuthResult.ok:
    case AuthResult.staff:
    case AuthResult.manager:
      return '';
    case AuthResult.error:
      return '${AppLocalization.get('generic_error')}${outcome.message != null ? '\n${outcome.message}' : ''}';
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showMessage(String text, {Color color = Colors.red}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  Future<void> _login() async {
    final phone = _phoneController.text.trim();
    final password = _passwordController.text;

    if (phone.isEmpty || password.isEmpty) {
      _showMessage(AppLocalization.get('fill_required'), color: Colors.orange);
      return;
    }

    setState(() => _loading = true);
    final outcome = await FirebaseService.signIn(phone, password);
    if (!mounted) return;
    setState(() => _loading = false);

    if ((outcome.result == AuthResult.ok || outcome.result == AuthResult.staff) && outcome.account != null) {
      final account = outcome.account!;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) =>
              outcome.result == AuthResult.staff ? StaffDashboardScreen(account: account) : PatientDashboardScreen(account: account),
        ),
        (route) => false,
      );
      return;
    }
    if (outcome.result == AuthResult.staffPending && outcome.account != null) {
      Navigator.pushAndRemoveUntil(
          context, MaterialPageRoute(builder: (_) => StaffPendingScreen(uid: outcome.account!.uid, name: outcome.account!.name)), (route) => false);
      return;
    }
    final isStaffInfo = outcome.result == AuthResult.staffPending;
    _showMessage(authMessage(outcome), color: isStaffInfo ? Colors.blueGrey : Colors.red);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(backgroundColor: const Color(0xFF2C7A7B), title: Text(AppLocalization.get('login_title')), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 30),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.person_outline, color: Color(0xFF2C7A7B)),
                labelText: AppLocalization.get('phone_or_email'),
                hintText: '0770xxxxxxx / name@gmail.com',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF2C7A7B)),
                labelText: AppLocalization.get('password'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onSubmitted: (_) => _loading ? null : _login(),
            ),
            const SizedBox(height: 25),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _loading ? null : _login,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2C7A7B),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: _loading
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text(
                        AppLocalization.get('login_btn'),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
              ),
            ),
            if (FirebaseService.smsVerificationEnabled)
              TextButton(
                onPressed: _loading ? null : () => showForgotPasswordDialog(context),
                child: Text(AppLocalization.get('forgot_password'), style: const TextStyle(color: Color(0xFF2C7A7B))),
              ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () => showManagerLoginDialog(context),
                  icon: const Icon(Icons.admin_panel_settings_outlined, color: Color(0xFF2C7A7B)),
                  label: Text(AppLocalization.get('manager'), style: const TextStyle(color: Color(0xFF2C7A7B))),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () => showAdminLoginDialog(context),
                  icon: const Icon(Icons.verified_user_outlined, color: Color(0xFF2C7A7B)),
                  label: Text(AppLocalization.get('admin_login_btn'), style: const TextStyle(color: Color(0xFF2C7A7B))),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// دیالۆگی چوونەژوورەوەی بەڕێوەبەر بە ئیمەیڵ و پاسۆرد
// (ئەکاونتی بەڕێوەبەر تەنها لە Firebase Console دروست دەکرێت، نەک لە ناو ئەپ)
void showManagerLoginDialog(BuildContext context) {
  showDialog(context: context, builder: (dialogContext) => const _ManagerLoginDialog()).then((result) {
    if (result == true && context.mounted) {
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const ManagerDashboardScreen()), (route) => false);
    }
  });
}

class _ManagerLoginDialog extends StatefulWidget {
  const _ManagerLoginDialog();

  @override
  State<_ManagerLoginDialog> createState() => _ManagerLoginDialogState();
}

class _ManagerLoginDialogState extends State<_ManagerLoginDialog> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_emailController.text.trim().isEmpty || _passwordController.text.isEmpty) {
      setState(() => _error = AppLocalization.get('fill_required'));
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final outcome = await FirebaseService.signInManager(_emailController.text, _passwordController.text);
    if (!mounted) return;
    if (outcome.result == AuthResult.manager) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _loading = false;
      _error = outcome.result == AuthResult.wrongCredentials ? AppLocalization.get('manager_code_error') : authMessage(outcome);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppLocalization.get('manager_code_title')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(AppLocalization.get('manager_code_desc')),
            const SizedBox(height: 12),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: AppLocalization.get('email_label'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(labelText: AppLocalization.get('password'), border: const OutlineInputBorder()),
              onSubmitted: (_) => _loading ? null : _submit(),
            ),
            if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: const TextStyle(color: Colors.red))],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _loading ? null : () => Navigator.pop(context, false), child: Text(AppLocalization.get('cancel'))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
          onPressed: _loading ? null : _submit,
          child: _loading
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : Text(AppLocalization.get('login_btn'), style: const TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

// دیالۆگی چوونەژوورەوەی ئادمین: مۆبایل + پاسۆرد + کۆدی ئادمین (جیاواز لە بەڕێوەبەر)
void showAdminLoginDialog(BuildContext context) {
  showDialog<AuthOutcome>(context: context, builder: (dialogContext) => const _AdminLoginDialog()).then((outcome) {
    if (outcome != null && outcome.account != null && context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => StaffDashboardScreen(account: outcome.account!)),
        (route) => false,
      );
    }
  });
}

class _AdminLoginDialog extends StatefulWidget {
  const _AdminLoginDialog();

  @override
  State<_AdminLoginDialog> createState() => _AdminLoginDialogState();
}

class _AdminLoginDialogState extends State<_AdminLoginDialog> {
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_phoneController.text.trim().isEmpty || _passwordController.text.isEmpty || _codeController.text.trim().isEmpty) {
      setState(() => _error = AppLocalization.get('fill_required'));
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final outcome = await FirebaseService.signInAdmin(_phoneController.text, _passwordController.text, _codeController.text);
    if (!mounted) return;
    if (outcome.result == AuthResult.staff && outcome.account != null) {
      Navigator.pop(context, outcome);
      return;
    }
    setState(() {
      _loading = false;
      _error = authMessage(outcome);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppLocalization.get('admin_login_title')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: AppLocalization.get('phone_label'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(labelText: AppLocalization.get('password'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _codeController,
              obscureText: true,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: AppLocalization.get('admin_code_label'), border: const OutlineInputBorder()),
              onSubmitted: (_) => _loading ? null : _submit(),
            ),
            if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: const TextStyle(color: Colors.red))],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading
              ? null
              : () {
                  final nav = Navigator.of(context);
                  final root = nav.context;
                  nav.pop();
                  showAdminRegisterDialog(root);
                },
          child: Text(tr('تۆمارکردنی ئادمینی نوێ')),
        ),
        TextButton(onPressed: _loading ? null : () => Navigator.pop(context), child: Text(AppLocalization.get('cancel'))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
          onPressed: _loading ? null : _submit,
          child: _loading
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : Text(AppLocalization.get('login_btn'), style: const TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

// لەبیرچوونی پاسۆرد: ژمارە + پاسۆردی نوێ ← کۆدی SMS ← پاسۆرد دەگۆڕدرێت
Future<void> showForgotPasswordDialog(BuildContext context) async {
  final phone = TextEditingController();
  final pass = TextEditingController();
  final messenger = ScaffoldMessenger.of(context);
  void snack(String t, Color c) => messenger.showSnackBar(SnackBar(content: Text(t), backgroundColor: c));

  final go = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(AppLocalization.get('forgot_title')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: AppLocalization.get('phone_label'),
              hintText: '0770xxxxxxx',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: pass,
            obscureText: true,
            decoration: InputDecoration(labelText: AppLocalization.get('new_password'), border: const OutlineInputBorder()),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(AppLocalization.get('cancel'))),
        ElevatedButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
          child: Text(AppLocalization.get('send_code'), style: const TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );
  final phoneText = phone.text.trim();
  final newPass = pass.text;
  phone.dispose();
  pass.dispose();
  if (go != true || !context.mounted) return;

  if (!AppStore.isValidPhone(phoneText)) {
    snack(AppLocalization.get('phoneError'), Colors.red);
    return;
  }
  if (!AppStore.isValidPassword(newPass)) {
    snack(AppLocalization.get('password_rules'), Colors.red);
    return;
  }
  if (!await verifyPhoneWithSms(context, phoneText)) return;
  final outcome = await FirebaseService.resetPasswordAfterSms(newPass);
  if (outcome.result == AuthResult.ok) {
    snack(AppLocalization.get('password_changed'), Colors.green);
  } else {
    snack(authMessage(outcome), Colors.red);
  }
}
