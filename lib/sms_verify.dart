// sms_verify.dart
// ناردنی کۆدی SMS و پەنجەرەی نووسینی کۆدەکە (بۆ خۆتۆمارکردن و لەبیرچوونی پاسۆرد)
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'app_store.dart';
import 'firebase_service.dart';
import 'main.dart';

String _smsError(FirebaseAuthException e) {
  switch (e.code) {
    case 'too-many-requests':
    case 'quota-exceeded':
      return AppLocalization.get('sms_quota');
    case 'invalid-phone-number':
      return AppLocalization.get('phoneError');
    case 'network-request-failed':
      return AppLocalization.get('network_error');
    default:
      return '${AppLocalization.get('sms_send_failed')}\n${e.code}';
  }
}

// ئەگەر کۆدەکە دروست بوو true دەگەڕێنێتەوە (بەکارهێنەرەکە بە مۆبایلەکەی چووەتە ژوورەوە)
Future<bool> verifyPhoneWithSms(BuildContext context, String phone) async {
  final messenger = ScaffoldMessenger.of(context);
  ConfirmationResult confirmation;
  try {
    confirmation = await FirebaseService.sendSmsCode(phone);
  } on FirebaseAuthException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(_smsError(e)), backgroundColor: Colors.red));
    return false;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('${AppLocalization.get('sms_send_failed')}\n$e'), backgroundColor: Colors.red));
    return false;
  }
  if (!context.mounted) return false;

  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SmsCodeDialog(phone: AppStore.canonicalPhone(phone), confirmation: confirmation),
  );
  return ok == true;
}

class _SmsCodeDialog extends StatefulWidget {
  final String phone;
  final ConfirmationResult confirmation;
  const _SmsCodeDialog({required this.phone, required this.confirmation});

  @override
  State<_SmsCodeDialog> createState() => _SmsCodeDialogState();
}

class _SmsCodeDialogState extends State<_SmsCodeDialog> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final code = AppStore.normalizeDigits(_code.text.trim());
    if (code.length != 6) {
      setState(() => _error = AppLocalization.get('sms_wrong_code'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.confirmation.confirm(code);
      if (mounted) Navigator.pop(context, true);
    } on FirebaseAuthException catch (e) {
      setState(() {
        _busy = false;
        _error = (e.code == 'invalid-verification-code' || e.code == 'code-expired')
            ? AppLocalization.get('sms_wrong_code')
            : _smsError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppLocalization.get('sms_title')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${AppLocalization.get('sms_sent')}\n${widget.phone}', textAlign: TextAlign.center),
          const SizedBox(height: 14),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 6,
            autofocus: true,
            style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              hintText: '______',
              counterText: '',
              errorText: _error,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onSubmitted: (_) => _busy ? null : _confirm(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(AppLocalization.get('cancel')),
        ),
        ElevatedButton(
          onPressed: _busy ? null : _confirm,
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
          child: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : Text(AppLocalization.get('sms_confirm'), style: const TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}
