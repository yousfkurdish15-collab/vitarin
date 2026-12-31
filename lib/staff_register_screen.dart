import 'package:flutter/material.dart';
import 'tr.dart';
import 'login_screen.dart'; // بۆ دیالۆگی بەڕێوەبەر و پەیامەکانی Firebase
import 'app_store.dart';
import 'firebase_service.dart';
import 'catalog.dart';
import 'main.dart';
import 'sms_verify.dart';
import 'staff_pending_screen.dart';

class StaffRegisterScreen extends StatefulWidget {
  final String selectedLanguage; 
  const StaffRegisterScreen({super.key, required this.selectedLanguage});

  @override
  State<StaffRegisterScreen> createState() => _StaffRegisterScreenState();
}

class _StaffRegisterScreenState extends State<StaffRegisterScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController(); // ئارەزوومەندانە، بۆ چوونەژوورەوە بە ئیمەیڵ

  String? selectedRole; // ID ـی ڕۆڵ لە لیستی گۆڕاو
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  bool _isSubmitting = false;

  void _snack(String text, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  Future<void> _submit(Map<String, String> t) async {
    final String? chosenRole = selectedRole;

    // ١. خانە بەتاڵەکان
    if (_nameController.text.trim().isEmpty ||
        _phoneController.text.trim().isEmpty ||
        _passwordController.text.isEmpty ||
        chosenRole == null) {
      _snack(t['fillAll']!, Colors.orange);
      return;
    }

    // ٢. ناوی سیانی (لانیکەم ٣ بەش)
    if (_nameController.text.trim().split(RegExp(r'\s+')).length < 3) {
      _snack(t['nameError']!, Colors.red);
      return;
    }

    // ٣. پاسۆرد
    if (!AppStore.isValidPassword(_passwordController.text)) {
      _snack(t['passError']!, Colors.red);
      return;
    }

    // ٤. ژمارەی مۆبایل
    if (!AppStore.isValidPhone(_phoneController.text)) {
      _snack(t['phoneError']!, Colors.red);
      return;
    }

    // ٤.٠ ئیمەیڵ (ئارەزوومەندانە)
    final email = _emailController.text.trim();
    if (email.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      _snack(AppLocalization.get('email_invalid'), Colors.red);
      return;
    }

    // ٤.١ تەمەن و شوێن (بۆ پێداچوونەوەی ئادمین: ناو، شوێن، تەمەن، مۆبایل)
    final age = AppStore.parseAge(_ageController.text);
    if (age == null || age < 18) {
      _snack(t['ageError']!, Colors.red);
      return;
    }
    if (_addressController.text.trim().isEmpty) {
      _snack(t['fillAll']!, Colors.orange);
      return;
    }

    // وێنەی ناسنامە لابرا؛ بەڕێوەبەر ڕاستەوخۆ پەیوەندی دەکات و پەسەندی دەکات
    setState(() => _isSubmitting = true);

    final draft = UserAccount(
      name: _nameController.text,
      phone: _phoneController.text,
      email: email,
      staffRole: chosenRole,
      age: age.toString(),
      birthDate: _ageController.text.trim(),
      address: _addressController.text.trim(),
    );
    final pre = await FirebaseService.precheckRegistration(draft);
    if (!mounted) return;
    if (pre != null) {
      setState(() => _isSubmitting = false);
      _snack(authMessage(pre), Colors.red);
      return;
    }
    // پشتڕاستکردنەوەی ژمارە بە کۆدی SMS
    if (FirebaseService.smsVerificationEnabled && !await verifyPhoneWithSms(context, draft.phone)) {
      await FirebaseService.cancelSmsSession();
      if (mounted) setState(() => _isSubmitting = false);
      return;
    }
    final outcome = await FirebaseService.registerStaff(draft, _passwordController.text);
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (outcome.result == AuthResult.ok && draft.email.isNotEmpty) _snack(AppLocalization.get('email_verify_sent'), Colors.green);

    if (outcome.result != AuthResult.ok) {
      // ژمارەی تۆمارکراو: یان داواکاری پێشتر نێردراوە یان ئەکاونتی نەخۆشی پێوەیە
      _snack(outcome.result == AuthResult.phoneExists ? '${t['duplicateError']!}\n${authMessage(outcome)}' : authMessage(outcome), Colors.red);
      return;
    }

    // ڕاستەوخۆ دەچێتە شاشەی چاوەڕوانی و لە ژوورەوە دەمێنێتەوە تا بەڕێوەبەر پەسەندی دەکات
    final uid = FirebaseService.currentUid;
    if (uid == null) {
      _snack(t['reqDesc']!, Colors.green);
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => StaffPendingScreen(uid: uid, name: draft.name)), (route) => false);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _ageController.dispose();
    _addressController.dispose();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    String langKey = AppLocalization.currentLang;
    final bool isRtl = langKey != 'en';

    final Map<String, Map<String, String>> localizedTexts = {
      'ku': {
        'appBarTitle': 'خۆتۆمارکردنی ستاف',
        'roleLabel': 'ڕۆڵی ستاف',
        'nameLabel': 'ناوی سیانی',
        'passLabel': 'پاسۆرد (پیت و ژمارە)',
        'phoneLabel': 'ژمارەی مۆبایل',
        'ageLabel': 'تەمەن',
        'addressLabel': 'شوێن (شار و گەڕەک)',
        'ageError': 'تکایە ڕۆژی لەدایکبوونت هەڵبژێرە (لانیکەم ١٨ ساڵ)',
        'submitBtn': 'ناردنی داواکاری یان چوونەژوورەوە',
        'fillAll': 'تکایە هەموو خانەکان بە دروستی پڕبکەرەوە',
        'nameError': 'تکایە ناوی سیانی (لانیکەم ٣ ناو) داخل بکە',
        'passError': 'پاسۆرد دەبێت لانیکەم ٦ پیت بێت و پیت و ژمارەی تێدابێت',
        'phoneError': 'ژمارەی مۆبایل دروست نییە (نموونە: 07701234567)',
        'duplicateError': 'داواکارییەک بەم ژمارەیە پێشتر نێردراوە',
        'reqTitle': 'ناردنی داواکاری',
        'reqDesc': 'داواکارییەکەت نێردرا بۆ بەڕێوەبەر، تاوەکو پەسەند نەکرێت ناتوانیت بچیتە ژوورەوە.',
        'ok': 'باشە',
      },
      'ar': {
        'appBarTitle': 'تسجيل الموظفين',
        'roleLabel': 'دور الموظف / المدير',
        'nameLabel': 'الاسم الثلاثي (مثال: علي أحمد محمد)',
        'passLabel': 'كلمة المرور (حروف وأرقام)',
        'phoneLabel': 'رقم الهاتف',
        'ageLabel': 'العمر',
        'addressLabel': 'الموقع (المدينة والحي)',
        'ageError': 'يرجى اختيار تاريخ الميلاد (١٨ سنة على الأقل)',
        'submitBtn': 'إرسال الطلب أو تسجيل الدخول',
        'fillAll': 'يرجى ملء جميع الحقول بشكل صحيح',
        'nameError': 'يرجى إدخال الاسم الثلاثي (3 أسماء على الأقل)',
        'passError': 'كلمة المرور ٦ أحرف على الأقل وتحتوي على حروف وأرقام',
        'phoneError': 'رقم الهاتف غير صحيح (مثال: 07701234567)',
        'duplicateError': 'تم إرسال طلب بهذا الرقم مسبقاً',
        'reqTitle': 'إرسال الطلب',
        'reqDesc': 'تم إرسال طلبك إلى المدير، لا يمكنك تسجيل الدخول حتى يتم الموافقة عليه.',
        'ok': 'حسناً',
      },
      'en': {
        'appBarTitle': 'Staff Registration',
        'roleLabel': 'Role',
        'nameLabel': 'Full Name (e.g. John Smith Doe)',
        'passLabel': 'Password (Letters & Numbers)',
        'phoneLabel': 'Phone Number',
        'ageLabel': 'Age',
        'addressLabel': 'Location (city and district)',
        'ageError': 'Please choose your date of birth (at least 18)',
        'submitBtn': 'Submit Request / Login',
        'fillAll': 'Please fill all fields correctly',
        'nameError': 'Please enter your full name (at least 3 words)',
        'passError': 'Password must be at least 6 characters with letters and numbers',
        'phoneError': 'Invalid phone number (e.g. 07701234567)',
        'duplicateError': 'A request with this number was already sent',
        'reqTitle': 'Request Sent',
        'reqDesc': 'Your request has been sent to the manager. You cannot log in until approved.',
        'ok': 'OK',
      },
    };

    // بەپێی بەڵگەنامە: «بەڕێوەبەر» لێرە پیشان نادرێت. بەڕێوەبەر تەنها لە شاشەی چوونەژوورەوە دەچێتە ژوورەوە.

    final t = localizedTexts[langKey] ?? localizedTexts['ku']!;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2C7A7B),
        title: Text(t['appBarTitle']!, textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ValueListenableBuilder<int>(
              valueListenable: Catalog.version,
              builder: (context, _, __) {
                final items = <DropdownMenuItem<String>>[
                  for (final role in Catalog.active(Catalog.staffRoles))
                    DropdownMenuItem(value: role.id, child: Text(role.name(langKey))),
                ];
                // ئەگەر بەڕێوەبەر ڕۆڵێکی لابرد، هەڵبژاردنەکە بەتاڵ دەبێتەوە (بۆ ڕێگری لە کڕاش)
                final value = items.any((i) => i.value == selectedRole) ? selectedRole : null;
                return DropdownButtonFormField<String>(
                  value: value,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.badge_outlined, color: Color(0xFF2C7A7B)),
                    labelText: t['roleLabel'],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: items,
                  onChanged: (value) => setState(() => selectedRole = value),
                );
              },
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.person_outline, color: Color(0xFF2C7A7B)),
                labelText: t['nameLabel'],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF2C7A7B)),
                labelText: t['passLabel'],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.phone_outlined, color: Color(0xFF2C7A7B)),
                labelText: t['phoneLabel'],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.email_outlined, color: Color(0xFF2C7A7B)),
                labelText: AppLocalization.get('email_optional'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _ageController,
              readOnly: true,
              onTap: () async {
                final d = await AppStore.pickBirthDate(context, _ageController.text);
                if (d != null) setState(() => _ageController.text = d);
              },
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.cake_outlined, color: Color(0xFF2C7A7B)),
                suffixIcon: const Icon(Icons.calendar_month, color: Color(0xFF2C7A7B)),
                labelText: tr('ڕۆژی لەدایکبوون'),
                helperText: AppStore.parseAge(_ageController.text) == null ? null : tr('تەمەن: {0} ساڵ', [AppStore.parseAge(_ageController.text)]),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _addressController,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.location_on_outlined, color: Color(0xFF2C7A7B)),
                labelText: t['addressLabel'],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 20),

            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : () => _submit(t),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2C7A7B),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: _isSubmitting
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text(
                        t['submitBtn']!,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}