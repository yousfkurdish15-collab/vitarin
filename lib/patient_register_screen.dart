import 'patient_extras.dart';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'ui_theme.dart';
import 'tr.dart';
import 'package:image_picker/image_picker.dart';
import 'location_helper.dart';
import 'patient_dashboard_screen.dart';
import 'app_store.dart';
import 'catalog.dart';
import 'firebase_service.dart';
import 'login_screen.dart'; // بۆ پەیامەکانی Firebase
import 'main.dart';
import 'sms_verify.dart';

class PatientRegisterScreen extends StatefulWidget {
  final String currentLanguage; // وەرگرتنی زمان (ku, ar, en)

  const PatientRegisterScreen({super.key, this.currentLanguage = 'ku'});

  @override
  State<PatientRegisterScreen> createState() => _PatientRegisterScreenState();
}

class _PatientRegisterScreenState extends State<PatientRegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _otherDiseaseController = TextEditingController();
  bool? _hasChronic; // پرسیاری بەڵێ/نەخێر (بەپێی بەڵگەنامە)
  Uint8List? _photo; // وێنەی پڕۆفایل (ئارەزوومەندانە)
  final TextEditingController _addressController = TextEditingController();

  String? _selectedGender;
  String? _selectedBloodGroup;
  bool _isLocating = false;
  bool _isSubmitting = false;

  // لیستی نەخۆشییەکان لە catalog دێت (بەڕێوەبەر خاڵی بۆ زیاد و کەم دەکات)
  final Set<String> _selectedDiseases = {};
  final Map<String, dynamic> _allergies = {};

  // فەنکشنی وەرگێڕانی دەقەکان بەپێی زمانی نێردراو
  String getLocalizedText(String key) {
    Map<String, Map<String, String>> texts = {
      'ku': {
        'title': 'تۆمارکردنی نەخۆش',
        'section1': '١. زانیارییە کەسییەکان',
        'name_label': 'ناوی سیانی',
        'name_error1': 'تکایە ناوی سیانی پڕبکەرەوە',
        'name_error2': 'تکایە ناوی سیانی (لانیکەم ٣ بەش) بنووسە!',
        'pass_label': 'پاسۆرد (پێویستە پیت و ژمارەی تیابێت)',
        'pass_hint': 'نموونە: abcd1234',
        'pass_error1': 'تکایە پاسۆرد دابنە',
        'pass_error2': 'پاسۆرد دەبێت لانیکەم ٦ پیت بێت و پیت و ژمارەی تێدابێت!',
        'age_invalid': 'ڕۆژی لەدایکبوون دروست نییە',
        'phone_label': 'ژمارەی مۆبایل (پێویستە)',
        'phone_error': 'ئەم بەشەت جێهێشتووە! تکایە ژمارەی مۆبایل بنووسە',
        'phone_format_error': 'ژمارەکە دروست نییە (نموونە: 07701234567)',
        'age_label': 'تەمەن (بە ژمارە یان موالید)',
        'age_error': 'تکایە ڕۆژی لەدایکبوونت هەڵبژێرە',
        'gender_label': 'ڕەگەز',
        'male': 'نێر (Male)',
        'female': 'مێ (Female)',
        'blood_label': 'گروپی خوێن',
        'section2': '٢. زانیاری شوێن و لۆکەیشن (Location)',
        'address_label': 'ناونیشان (بە دەستی یان GPS)',
        'address_error': 'تکایە ناونیشان یان لۆکەیشن دیاری بکە',
        'gps_tooltip': 'دیاریکردنی شوێن بە GPS',
        'section3': '٣. نەخۆشییە درێژخایەنەکان',
        'disease_subtitle': 'ئایا هیچ نەخۆشییەکی درێژخایەنت هەیە؟',
        'submit_btn': 'تۆمارکردن و دروستکردنی ئەکاونت',
        'select_all_error': 'تکایە ڕەگەز و گرووپی خوێن هەڵبژێرە',
      },
      'ar': {
        'title': 'تسجيل المريض',
        'section1': '١. المعلومات الشخصية',
        'name_label': 'الاسم الثلاثي (مثال: آرا علي أحمد)',
        'name_error1': 'يرجى ملء الاسم الثلاثي',
        'name_error2': 'يرجى كتابة الاسم الثلاثي (٣ أجزاء على الأقل)!',
        'pass_label': 'كلمة المرور (أحرف وأرقام)',
        'pass_hint': 'مثال: abcd1234',
        'pass_error1': 'يرجى إدخال كلمة المرور',
        'pass_error2': 'كلمة المرور يجب أن تكون ٦ أحرف على الأقل وتحتوي على أحرف وأرقام!',
        'age_invalid': 'تاريخ الميلاد غير صحيح',
        'phone_label': 'رقم الهاتف (مطلوب)',
        'phone_error': 'لقد تركت هذا الحقل فارغاً! يرجى إدخال رقم الهاتف',
        'phone_format_error': 'الرقم غير صحيح (مثال: 07701234567)',
        'age_label': 'العمر (رقم أو سنة الميلاد)',
        'age_error': 'يرجى اختيار تاريخ الميلاد',
        'gender_label': 'الجنس',
        'male': 'ذكر (Male)',
        'female': 'أنثى (Female)',
        'blood_label': 'فصيلة الدم',
        'section2': '٢. معلومات الموقع (Location)',
        'address_label': 'العنوان (يدوياً أو عبر GPS)',
        'address_error': 'يرجى تحديد العنوان أو الموقع',
        'gps_tooltip': 'تحديد الموقع عبر GPS',
        'section3': '٣. الأمراض المزمنة',
        'disease_subtitle': 'هل تعاني من أي أمراض مزمنة؟',
        'submit_btn': 'تسجيل وإنشاء الحساب',
        'select_all_error': 'يرجى اختيار الجنس وفصيلة الدم',
      },
      'en': {
        'title': 'Patient Register',
        'section1': '1. Personal Information',
        'name_label': 'Full Name (Three parts)',
        'name_error1': 'Please enter your full name',
        'name_error2': 'Please enter at least three name parts!',
        'pass_label': 'Password (Letters & Numbers)',
        'pass_hint': 'Example: abcd1234',
        'pass_error1': 'Please enter a password',
        'pass_error2': 'Password must be at least 6 characters with letters and numbers!',
        'age_invalid': 'Date of birth is not valid',
        'phone_label': 'Phone Number (Required)',
        'phone_error': 'You left this field empty! Please enter phone number',
        'phone_format_error': 'Invalid number (e.g. 07701234567)',
        'age_label': 'Age or Birth Year',
        'age_error': 'Please choose your date of birth',
        'gender_label': 'Gender',
        'male': 'Male',
        'female': 'Female',
        'blood_label': 'Blood Group',
        'section2': '2. Location Information',
        'address_label': 'Address (Manual or GPS)',
        'address_error': 'Please specify your address',
        'gps_tooltip': 'Get location via GPS',
        'section3': '3. Chronic Diseases',
        'disease_subtitle': 'Do you have any chronic diseases?',
        'submit_btn': 'Register and Create Account',
        'select_all_error': 'Please select gender and blood group',
      },
    };
    return texts[widget.currentLanguage]?[key] ?? texts['ku']![key] ?? key;
  }



  @override
  void dispose() {
    _nameController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _ageController.dispose();
    _emailController.dispose();
    _otherDiseaseController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _showError(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: VC.red),
    );
  }

  // وەرگرتنی لۆکەیشنی ڕاستەقینە (پێشتر دەقێکی جێگیر "Sulaymaniyah, Kanybam" دادەنرا)
  Future<void> _fillGpsLocation() async {
    setState(() => _isLocating = true);
    final position = await getCurrentPositionOrShowError(context);
    if (!mounted) return;
    setState(() => _isLocating = false);
    if (position == null) return;
    final coords = 'GPS: ${formatPosition(position)}';
    setState(() => _addressController.text = coords);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalization.get('gps_got')), backgroundColor: VC.green),
    );
  }

  Future<void> _pickPhoto() async {
    // قەبارە زۆر بچووک دەکرێتەوە بۆ کەمکردنەوەی تێچوو
    final XFile? image = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 60, maxWidth: 512, maxHeight: 512);
    if (image == null) return;
    final bytes = await image.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 300 * 1024) {
      _showError(AppLocalization.get('image_too_big'));
      return;
    }
    setState(() => _photo = bytes);
  }

  Future<void> _submitRegistration() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedGender == null || _selectedBloodGroup == null) {
      _showError(getLocalizedText('select_all_error'));
      return;
    }

    if (_hasChronic == null) {
      _showError(AppLocalization.get('chronic_question_error'));
      return;
    }

    // نەخۆشییەکان وەک کلیل (disease_bp ...) هەڵدەگیرێن، بۆ ئەوەی لەگەڵ گۆڕینی زمان دروست پیشان بدرێن.
    // تێبینی «نەخۆشی تر» وەک دەقی خۆی زیاد دەکرێت.
    final List<String> selectedDiseases = _hasChronic == true ? _selectedDiseases.toList() : <String>[];
    final otherNote = _otherDiseaseController.text.trim();
    if (_hasChronic == true && otherNote.isNotEmpty) selectedDiseases.add(otherNote);
    if (_hasChronic == true && selectedDiseases.isEmpty) {
      _showError(AppLocalization.get('chronic_select_error'));
      return;
    }

    final draft = UserAccount(
      name: _nameController.text,
      phone: _phoneController.text,
      email: _emailController.text.trim(),
      age: AppStore.parseAge(_ageController.text)!.toString(),
      birthDate: _ageController.text.trim(),
      gender: _selectedGender!,
      bloodGroup: _selectedBloodGroup!,
      address: _addressController.text.trim(),
      chronicDiseases: selectedDiseases,
      allergies: cleanAllergies(_allergies),
    );

    // Firebase: پشکنینی بلۆک، دروستکردنی ئەکاونت (ژمارەی دووبارە ڕەتدەکرێتەوە) و هەڵگرتنی زانیاری
    setState(() => _isSubmitting = true);
    final pre = await FirebaseService.precheckRegistration(draft);
    if (!mounted) return;
    if (pre != null) {
      setState(() => _isSubmitting = false);
      _showError(authMessage(pre));
      return;
    }
    // پشتڕاستکردنەوەی ژمارە بە کۆدی SMS
    if (FirebaseService.smsVerificationEnabled && !await verifyPhoneWithSms(context, draft.phone)) {
      await FirebaseService.cancelSmsSession();
      if (mounted) setState(() => _isSubmitting = false);
      return;
    }
    final outcome = await FirebaseService.registerPatient(draft, _passwordController.text, photo: _photo);
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (outcome.result != AuthResult.ok || outcome.account == null) {
      _showError(authMessage(outcome));
      return;
    }
    if (draft.email.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalization.get('email_verify_sent')), backgroundColor: VC.green, duration: const Duration(seconds: 6)),
      );
    }

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => PatientDashboardScreen(account: outcome.account!)),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VC.bg,
      appBar: VAppBar(
        title: Text(getLocalizedText('title'), style: const TextStyle(color: VC.ink, fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                getLocalizedText('section1'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: VC.teal),
              ),
              const SizedBox(height: 12),

              // وێنەی پڕۆفایل (ئارەزوومەندانە)
              Center(
                child: GestureDetector(
                  onTap: _pickPhoto,
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 104,
                            height: 104,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const RadialGradient(colors: [Color(0xFFE3F4FB), Color(0xFFC6E6F3)]),
                              boxShadow: const [BoxShadow(color: Color(0x2217507A), blurRadius: 16, offset: Offset(0, 6))],
                              image: _photo != null ? DecorationImage(image: MemoryImage(_photo!), fit: BoxFit.cover) : null,
                            ),
                            child: _photo == null ? Center(child: sIcon(Icons.photo_camera, VC.navy, 50)) : null,
                          ),
                          PositionedDirectional(
                            start: 2,
                            bottom: 4,
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(color: VC.green, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                              child: const Icon(Icons.add, color: Colors.white, size: 18),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(AppLocalization.get('profile_photo_optional'), style: const TextStyle(fontSize: 12, color: VC.muted)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // ناوی سیانی
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  prefixIcon: vIcon(Icons.person_outline, VC.navy, size: 34),
                  labelText: getLocalizedText('name_label'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return getLocalizedText('name_error1');
                  }
                  List<String> nameParts = value.trim().split(RegExp(r'\s+'));
                  if (nameParts.length < 3) {
                    return getLocalizedText('name_error2');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 15),

              // پاسۆرد
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: InputDecoration(
                  prefixIcon: vIcon(Icons.lock_outline, VC.navy, size: 34),
                  labelText: getLocalizedText('pass_label'),
                  hintText: getLocalizedText('pass_hint'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return getLocalizedText('pass_error1');
                  }
                  if (!AppStore.isValidPassword(value)) {
                    return getLocalizedText('pass_error2');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 15),

              // ژمارەی مۆبایل
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  prefixIcon: vIcon(Icons.phone_outlined, VC.navy, size: 34),
                  labelText: getLocalizedText('phone_label'),
                  hintText: '0770xxxxxxx',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return getLocalizedText('phone_error');
                  }
                  // ژمارەی عێراقی: 07xxxxxxxxx (١١ ژمارە)
                  if (!AppStore.isValidPhone(value)) {
                    return getLocalizedText('phone_format_error');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 15),

              // تەمەن
              // ڕۆژی لەدایکبوون (نەک ژمارەی تەمەن): تەمەن خۆی هەژمار دەکرێت
              TextFormField(
                controller: _ageController,
                readOnly: true,
                onTap: () async {
                  final d = await AppStore.pickBirthDate(context, _ageController.text);
                  if (d != null) setState(() => _ageController.text = d);
                },
                decoration: InputDecoration(
                  prefixIcon: vIcon(Icons.cake_outlined, VC.navy, size: 34),
                  suffixIcon: const Icon(Icons.calendar_month, color: VC.teal),
                  labelText: tr('ڕۆژی لەدایکبوون'),
                  helperText: AppStore.parseAge(_ageController.text) == null ? null : tr('تەمەن: {0} ساڵ', [AppStore.parseAge(_ageController.text)]),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return getLocalizedText('age_error');
                  }
                  final age = AppStore.parseAge(value);
                  if (age == null) {
                    return getLocalizedText('age_invalid');
                  }
                  // بەپێی بەڵگەنامە: کەمترین تەمەن ١٤ ساڵ
                  if (age < 14) {
                    return AppLocalization.get('age_min_error');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 15),

              // ئیمەیڵ (ئارەزوومەندانە)
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  prefixIcon: vIcon(Icons.email_outlined, VC.navy, size: 34),
                  labelText: AppLocalization.get('email_optional'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                validator: (value) {
                  final v = (value ?? '').trim();
                  if (v.isEmpty) return null;
                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) return AppLocalization.get('email_invalid');
                  return null;
                },
              ),
              const SizedBox(height: 15),

              // ڕەگەز
              DropdownButtonFormField<String>(
                value: _selectedGender,
                decoration: InputDecoration(
                  prefixIcon: vIcon(Icons.wc, VC.navy, size: 34),
                  labelText: getLocalizedText('gender_label'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: [
                  DropdownMenuItem(value: 'male', child: Text(getLocalizedText('male'))),
                  DropdownMenuItem(value: 'female', child: Text(getLocalizedText('female'))),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedGender = value;
                  });
                },
              ),
              const SizedBox(height: 15),

              // گرووپی خوێن
              DropdownButtonFormField<String>(
                value: _selectedBloodGroup,
                decoration: InputDecoration(
                  prefixIcon: vIcon(Icons.bloodtype_outlined, VC.navy, size: 34),
                  labelText: getLocalizedText('blood_label'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']
                    .map((bg) => DropdownMenuItem(value: bg, child: Text(bg)))
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedBloodGroup = value;
                  });
                },
              ),
              const SizedBox(height: 25),

              Text(
                getLocalizedText('section2'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: VC.teal),
              ),
              const SizedBox(height: 12),

              // لۆکەیشن
              // بێ نووسین: دەست لێدان ڕاستەوخۆ شوێنی GPS وەردەگرێت
              TextFormField(
                controller: _addressController,
                readOnly: true,
                onTap: _isLocating ? null : _fillGpsLocation,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  prefixIcon: vIcon(Icons.location_on_outlined, VC.teal, size: 34),
                  suffixIcon: IconButton(
                    icon: _isLocating
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.my_location, color: VC.teal),
                    onPressed: _isLocating ? null : _fillGpsLocation,
                    tooltip: getLocalizedText('gps_tooltip'),
                  ),
                  labelText: getLocalizedText('gps_tooltip'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return getLocalizedText('address_error');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 25),

              Text(
                getLocalizedText('section3'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: VC.teal),
              ),
              const SizedBox(height: 5),
              Text(
                getLocalizedText('disease_subtitle'),
                style: const TextStyle(fontSize: 13, color: VC.muted),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: RadioListTile<bool>(
                      value: true,
                      groupValue: _hasChronic,
                      activeColor: VC.teal,
                      contentPadding: EdgeInsets.zero,
                      title: Text(AppLocalization.get('yes')),
                      onChanged: (v) => setState(() => _hasChronic = v),
                    ),
                  ),
                  Expanded(
                    child: RadioListTile<bool>(
                      value: false,
                      groupValue: _hasChronic,
                      activeColor: VC.teal,
                      contentPadding: EdgeInsets.zero,
                      title: Text(AppLocalization.get('no')),
                      onChanged: (v) => setState(() => _hasChronic = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // نەخۆشییەکان (تەنها ئەگەر وەڵام بەڵێ بوو، چەند دانەیەک دەکرێت هەڵبژێردرێن)
              if (_hasChronic == true) ...[
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: VC.lineDark),
                ),
                child: ValueListenableBuilder<int>(
                  valueListenable: Catalog.version,
                  builder: (context, _, __) => ListView(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: Catalog.active(Catalog.diseases).map((item) {
                      return CheckboxListTile(
                        activeColor: VC.teal,
                        title: Text(item.name(widget.currentLanguage), style: const TextStyle(fontSize: 14)),
                        value: _selectedDiseases.contains(item.id),
                        onChanged: (bool? value) {
                          setState(() {
                            if (value == true) {
                              _selectedDiseases.add(item.id);
                            } else {
                              _selectedDiseases.remove(item.id);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _otherDiseaseController,
                decoration: InputDecoration(
                  prefixIcon: vIcon(Icons.edit_note, VC.navy, size: 34),
                  labelText: AppLocalization.get('other_disease_note'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              ],
              const SizedBox(height: 14),
              // هەستیاری (ئارەزوومەندانە): دەرمان بە وێنە، خواردن، شتی تر
              AllergyEditor(value: _allergies),
              const SizedBox(height: 30),

              // دوگمەی تۆمارکردن
              VPrimaryButton(
                onPressed: _isSubmitting ? null : _submitRegistration,
                label: _isSubmitting
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text(getLocalizedText('submit_btn')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}