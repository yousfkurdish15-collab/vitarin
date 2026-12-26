import 'package:flutter/material.dart';
import 'main.dart';
import 'app_store.dart';
import 'location_helper.dart';
import 'firebase_service.dart';
import 'catalog.dart';
import 'tr.dart';
import 'contact_screens.dart';

class SettingsScreen extends StatefulWidget {
  final UserAccount account;
  final String currentLanguage; // وەرگرتنی زمانی ئێستا لە داشبۆردەوە
  final void Function(String language) onUpdated; // داشبۆرد ئاگادار دەکاتەوە بۆ نوێکردنەوەی شاشە

  const SettingsScreen({
    super.key,
    required this.account,
    required this.currentLanguage,
    required this.onUpdated,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late String name;
  late String phone;
  late String age;
  late String gender;
  late String bloodGroup;
  late String address;
  late List<String> diseases;
  late String currentLanguage;
  

  @override
  void initState() {
    super.initState();
    name = widget.account.name;
    phone = widget.account.phone;
    age = widget.account.age;
    gender = widget.account.gender;
    bloodGroup = widget.account.bloodGroup;
    address = widget.account.address;
    diseases = List.from(widget.account.chronicDiseases);
    currentLanguage = widget.currentLanguage;
  }

  Future<void> _goHome() async {
    await FirebaseService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const HomeScreen()),
      (route) => false,
    );
  }

  // وەرگێڕانی دەقەکان بەپێی هەڵبژاردنی زمان
  String getLocalizedText(String key) {
    Map<String, Map<String, String>> texts = {
      'ku': {
        'settings_title': 'ڕێکخستنەکان',
        'edit_name': 'گۆڕینی ناو',
        'edit_phone': 'گۆڕینی ژمارەی مۆبایل',
        'edit_age': 'گۆڕینی تەمەن (ژمارە یان موالید)',
        'edit_gender': 'گۆڕینی رەگەز (نێر / مێ)',
        'edit_blood': 'گۆڕینی گرووپی خوێن',
        'edit_password': 'گۆڕینی وشەی تێپەڕ (پاسۆرد)',
        'edit_location': 'گۆڕینی لۆکەیشن (GPS)',
        'edit_diseases': 'گۆڕینی نەخۆشییە درێژخایەنەکان',
        'edit_language': 'گۆڕینی زمان (کوردی، عەرەبی، ئینگلیزی)',
        'logout': 'دەرچوون لە ئەکاونت (Logout)',
        'delete_account': 'سڕینەوەی ئەکاونت (Delete Account)',
        'save': 'پاشەکەوتکردن',
        'cancel': 'پاشگەزبوونەوە',
        'add': 'زیادکردن',
        'no_disease': 'هیچ نەخۆشییەک تۆمار نەکراوە',
        'disease_hint': 'ناوی نەخۆشی بنووسە...',
        'success': 'زانیارییەکان سەرکەوتووانە نوێ کراونەوە',
        'invalid_name': 'تکایە ناوی سیانی (لانیکەم ٣ بەش) بنووسە',
        'invalid_phone': 'ژمارەکە دروست نییە (نموونە: 07701234567)',
        'phone_taken': 'ئەم ژمارەیە هی ئەکاونتێکی ترە',
        'invalid_age': 'تەمەن دەبێت ژمارەیەک بێت لە نێوان ١ و ١٢٠',
        'male': 'نێر',
        'female': 'مێ',
        'diseases_count': 'نەخۆشی تۆمارکراوە',
        'password_rule': 'پاسۆرد دەبێت لانیکەم ٦ پیت بێت و پیت و ژمارەی تێدابێت',
      },
      'ar': {
        'settings_title': 'الإعدادات',
        'edit_name': 'تعديل الاسم',
        'edit_phone': 'تعديل رقم الهاتف',
        'edit_age': 'تعديل العمر (رقم أو سنة المواليد)',
        'edit_gender': 'تعديل الجنس (ذكر / أنثى)',
        'edit_blood': 'تعديل فصيلة الدم',
        'edit_password': 'تعديل كلمة المرور',
        'edit_location': 'تعديل الموقع (GPS)',
        'edit_diseases': 'تعديل الأمراض المزمنة',
        'edit_language': 'تغيير اللغة (كردي، عربي، إنجليزي)',
        'logout': 'تسجيل الخروج (Logout)',
        'delete_account': 'حذف الحساب (Delete Account)',
        'save': 'حفظ',
        'cancel': 'إلغاء',
        'add': 'إضافة',
        'no_disease': 'لا توجد أمراض مسجلة',
        'disease_hint': 'اكتب اسم المرض...',
        'success': 'تم تحديث البيانات بنجاح',
        'invalid_name': 'يرجى كتابة الاسم الثلاثي (٣ أجزاء على الأقل)',
        'invalid_phone': 'الرقم غير صحيح (مثال: 07701234567)',
        'phone_taken': 'هذا الرقم مستخدم في حساب آخر',
        'invalid_age': 'العمر يجب أن يكون رقماً بين ١ و ١٢٠',
        'male': 'ذكر',
        'female': 'أنثى',
        'diseases_count': 'أمراض مسجلة',
        'password_rule': 'كلمة المرور ٦ أحرف على الأقل وتحتوي على حروف وأرقام',
      },
      'en': {
        'settings_title': 'Settings',
        'edit_name': 'Edit Name',
        'edit_phone': 'Edit Phone Number',
        'edit_age': 'Edit Age (Number or Birth Year)',
        'edit_gender': 'Edit Gender (Male / Female)',
        'edit_blood': 'Edit Blood Group',
        'edit_password': 'Edit Password',
        'edit_location': 'Edit Location (GPS)',
        'edit_diseases': 'Edit Chronic Diseases',
        'edit_language': 'Change Language (Kurdish, Arabic, English)',
        'logout': 'Logout',
        'delete_account': 'Delete Account',
        'save': 'Save',
        'cancel': 'Cancel',
        'add': 'Add',
        'no_disease': 'No diseases recorded',
        'disease_hint': 'Enter disease name...',
        'success': 'Data updated successfully',
        'invalid_name': 'Please enter at least three name parts',
        'invalid_phone': 'Invalid number (e.g. 07701234567)',
        'phone_taken': 'This number belongs to another account',
        'invalid_age': 'Age must be a number between 1 and 120',
        'male': 'Male',
        'female': 'Female',
        'diseases_count': 'diseases recorded',
        'password_rule': 'Password must be at least 6 characters with letters and numbers',
      },
    };
    return texts[currentLanguage]?[key] ?? key;
  }

  // گۆڕانکارییەکان دەچنە Firebase. ئەگەر شکستی هێنا، زانیارییە کۆنەکان دەگەڕێنەوە
  Future<void> _saveChanges() async {
    final a = widget.account;
    final old = UserAccount.fromMap(a.uid, a.toMap());
    a
      ..name = name
      ..age = age
      ..gender = gender
      ..bloodGroup = bloodGroup
      ..address = address
      ..chronicDiseases = List.from(diseases);
    widget.onUpdated(currentLanguage);
    try {
      await FirebaseService.updateProfile(a);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(getLocalizedText('success')), backgroundColor: Colors.green),
      );
    } catch (e) {
      a
        ..name = old.name
        ..age = old.age
        ..gender = old.gender
        ..bloodGroup = old.bloodGroup
        ..address = old.address
        ..chronicDiseases = old.chronicDiseases;
      if (!mounted) return;
      setState(() {
        name = old.name;
        age = old.age;
        gender = old.gender;
        bloodGroup = old.bloodGroup;
        address = old.address;
        diseases = List.from(old.chronicDiseases);
      });
      widget.onUpdated(currentLanguage);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${AppLocalization.get('generic_error')}\n$e'), backgroundColor: Colors.red),
      );
    }
  }

  // دیالۆگێک بە یەک یان دوو خانەی پاسۆرد (بۆ گۆڕینی پاسۆرد و سڕینەوەی ئەکاونت)
  // onSubmit کلیلی هەڵە دەگەڕێنێتەوە یان null بۆ سەرکەوتن
  void _showPasswordActionDialog({
    required String title,
    required bool withNewPassword,
    required Color color,
    required Future<String?> Function(String current, String newPassword) onSubmit,
    required VoidCallback onSuccess,
  }) {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    bool busy = false;
    String? error;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> submit() async {
            if (currentController.text.isEmpty) return;
            if (withNewPassword && !AppStore.isValidPassword(newController.text)) {
              setDialogState(() => error = getLocalizedText('password_rule'));
              return;
            }
            setDialogState(() {
              busy = true;
              error = null;
            });
            final result = await onSubmit(currentController.text, newController.text);
            if (!dialogContext.mounted) return;
            if (result == null) {
              Navigator.pop(dialogContext);
              onSuccess();
            } else {
              setDialogState(() {
                busy = false;
                error = AppLocalization.get(result);
              });
            }
          }

          return AlertDialog(
            title: Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!withNewPassword) ...[
                    Text(AppLocalization.get('delete_keeps_records'), style: const TextStyle(color: Colors.orange)),
                    const SizedBox(height: 8),
                    Text(AppLocalization.get('confirm_with_password')),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: currentController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: AppLocalization.get('current_password'),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  if (withNewPassword) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: newController,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: AppLocalization.get('new_password'),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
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
                child: Text(getLocalizedText('cancel'), style: const TextStyle(color: Colors.grey)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: color),
                onPressed: busy ? null : submit,
                child: busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text(getLocalizedText('save'), style: const TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }


  // پەیامی هەڵە پیشان دەدات و false دەگەڕێنێتەوە بۆ ئەوەی دیالۆگ داناخرێت
  bool _rejectEdit(String key) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(getLocalizedText(key)), backgroundColor: Colors.red),
    );
    return false;
  }

  void _showEditDialog(String title, String initialValue, Function(String) onSaved, {bool obscure = false}) {
    final TextEditingController controller = TextEditingController(text: initialValue);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          obscureText: obscure,
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(getLocalizedText('cancel'), style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
            onPressed: () {
              final value = controller.text.trim();
              if (value.isEmpty) return; // ڕێگری لە بەتاڵکردنی ناو/ژمارە/پاسۆرد
              // ئەگەر onSaved بەهای false گەڕاندەوە (وەک پاسۆردی لاواز)، دیالۆگ داناخرێت
              if (onSaved(value) == false) return;
              Navigator.pop(context);
              _saveChanges();
              setState(() {});
            },
            child: Text(getLocalizedText('save'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showGenderDialog() {
    final List<String> genders = ['male', 'female'];
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(getLocalizedText('edit_gender'), style: const TextStyle(fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: genders.length,
            itemBuilder: (context, index) {
              String displayGender = genders[index] == 'male' ? getLocalizedText('male') : getLocalizedText('female');
              return ListTile(
                title: Text(displayGender, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2C7A7B))),
                onTap: () {
                  setState(() {
                    gender = genders[index];
                  });
                  Navigator.pop(context);
                  _saveChanges();
                },
              );
            },
          ),
        ),
      ),
    );
  }

  void _showBloodGroupDialog() {
    final List<String> bloodGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(getLocalizedText('edit_blood'), style: const TextStyle(fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: bloodGroups.length,
            itemBuilder: (context, index) {
              return ListTile(
                title: Text(bloodGroups[index], style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2C7A7B))),
                onTap: () {
                  setState(() {
                    bloodGroup = bloodGroups[index];
                  });
                  Navigator.pop(context);
                  _saveChanges();
                },
              );
            },
          ),
        ),
      ),
    );
  }

  void _showDiseasesDialog() {
    // خاڵەکان لە لیستی گۆڕاوی بەڕێوەبەرەوە دێن. ئەو نەخۆشییانەی نەخۆش خۆی نووسیونی
    // یان بەڕێوەبەر لای بردوون، هێشتا پیشان دەدرێن بۆ ئەوەی بتوانرێت لابدرێن.
    List<String> chipIds() {
      final ids = Catalog.active(Catalog.diseases).map((i) => i.id).toList();
      for (final d in diseases) {
        if (!ids.contains(d)) ids.add(d);
      }
      return ids;
    }
    final TextEditingController customController = TextEditingController();

    showDialog(
      context: context,
      barrierDismissible: false, // تەنها بە دوگمەی پاشەکەوت دادەخرێت، بۆ ئەوەی گۆڕانکاری ون نەبێت
      builder: (context) => StatefulBuilder(
        builder: (context, dialogSetState) => AlertDialog(
          title: Text(getLocalizedText('edit_diseases'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6.0,
                    runSpacing: 6.0,
                    children: chipIds().map((key) {
                      final bool isSelected = diseases.contains(key);
                      return ChoiceChip(
                        label: Text(Catalog.nameOf(Catalog.diseases, key)),
                        selected: isSelected,
                        selectedColor: const Color(0xFF2C7A7B).withValues(alpha: 0.2),
                        labelStyle: TextStyle(
                          color: isSelected ? const Color(0xFF2C7A7B) : Colors.black87,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                        onSelected: (selected) {
                          dialogSetState(() {
                            if (selected) {
                              if (!diseases.contains(key)) diseases.add(key);
                            } else {
                              diseases.remove(key);
                            }
                          });
                          setState(() {});
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: customController,
                          decoration: InputDecoration(
                            hintText: getLocalizedText('disease_hint'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
                        onPressed: () {
                          if (customController.text.isNotEmpty) {
                            dialogSetState(() {
                              if (!diseases.contains(customController.text)) diseases.add(customController.text);
                              customController.clear();
                            });
                            setState(() {});
                          }
                        },
                        child: Text(getLocalizedText('add'), style: const TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
              onPressed: () {
                Navigator.pop(context);
                _saveChanges();
              },
              child: Text(getLocalizedText('save'), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _showLanguageDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('هەڵبژاردنی زمان / Select Language', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('کوردی (Kurdish)'),
              onTap: () {
                setState(() => currentLanguage = 'ku');
                Navigator.pop(context);
                _saveChanges();
              },
            ),
            ListTile(
              title: const Text('عەرەبی (Arabic)'),
              onTap: () {
                setState(() => currentLanguage = 'ar');
                Navigator.pop(context);
                _saveChanges();
              },
            ),
            ListTile(
              title: const Text('ئینگلیزی (English)'),
              onTap: () {
                setState(() => currentLanguage = 'en');
                Navigator.pop(context);
                _saveChanges();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showConfirmDialog(String title, String message, Color buttonColor, VoidCallback onConfirmed) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title, style: TextStyle(color: buttonColor, fontWeight: FontWeight.bold)),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(getLocalizedText('cancel'), style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: buttonColor),
            onPressed: () {
              Navigator.pop(context);
              onConfirmed();
            },
            child: const Text('بەڵێ / Yes', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ڕەگەز لێرە بەپێی زمان دەگۆڕێت
    String displayGender = gender == 'female' 
        ? getLocalizedText('female') 
        : (gender == 'male' ? getLocalizedText('male') : gender);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          getLocalizedText('settings_title'),
          style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0),
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 2))],
            ),
            child: Column(
              children: [
                // ناو
                ListTile(
                  leading: const Icon(Icons.person_outline, color: Color(0xFF2C7A7B)),
                  title: Text(getLocalizedText('edit_name')),
                  subtitle: Text(name, style: const TextStyle(color: Colors.grey)),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                  onTap: () => _showEditDialog(getLocalizedText('edit_name'), name, (val) {
                    // هەمان یاسای تۆمارکردن: لانیکەم ٣ بەش
                    if (val.split(RegExp(r'\s+')).length < 3) return _rejectEdit('invalid_name');
                    name = val;
                    return true;
                  }),
                ),
                const Divider(height: 1),
                // ژمارە مۆبایل
                ListTile(
                  leading: const Icon(Icons.phone_outlined, color: Color(0xFF2C7A7B)),
                  title: Text(getLocalizedText('edit_phone')),
                  subtitle: Text(phone, style: const TextStyle(color: Colors.grey)),
                  // ژمارە ناسنامەی چوونەژوورەوەیە لە Firebase، بۆیە ناگۆڕدرێت
                  trailing: const Icon(Icons.lock_outline, size: 18, color: Colors.grey),
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(AppLocalization.get('phone_locked'))),
                  ),
                ),
                const Divider(height: 1),
                // تەمەن
                ListTile(
                  leading: const Icon(Icons.cake_outlined, color: Color(0xFF2C7A7B)),
                  title: Text(getLocalizedText('edit_age')),
                  subtitle: Text(age, style: const TextStyle(color: Colors.grey)),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                  onTap: () => _showEditDialog(getLocalizedText('edit_age'), age, (val) {
                    final n = AppStore.parseAge(val);
                    if (n == null) return _rejectEdit('invalid_age');
                    age = n.toString();
                    return true;
                  }),
                ),
                const Divider(height: 1),
                // رەگەز (ئێستا بەپێی زمان دەگۆڕێت)
                ListTile(
                  leading: const Icon(Icons.wc, color: Color(0xFF2C7A7B)),
                  title: Text(getLocalizedText('edit_gender')),
                  subtitle: Text(displayGender, style: const TextStyle(color: Colors.grey)),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                  onTap: _showGenderDialog,
                ),
                const Divider(height: 1),
                // گرووپی خوێن
                ListTile(
                  leading: const Icon(Icons.bloodtype_outlined, color: Color(0xFF2C7A7B)),
                  title: Text(getLocalizedText('edit_blood')),
                  subtitle: Text(bloodGroup, style: const TextStyle(color: Colors.grey)),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                  onTap: _showBloodGroupDialog,
                ),
                const Divider(height: 1),
                // پاسۆرد
                ListTile(
                  leading: const Icon(Icons.lock_outline, color: Color(0xFF2C7A7B)),
                  title: Text(getLocalizedText('edit_password')),
                  subtitle: const Text('••••••••', style: TextStyle(color: Colors.grey)),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                  // پاسۆردی ئێستا پێویستە، پاشان پاسۆردە نوێیەکە لە Firebase دەگۆڕدرێت
                  onTap: () => _showPasswordActionDialog(
                    title: getLocalizedText('edit_password'),
                    withNewPassword: true,
                    color: const Color(0xFF2C7A7B),
                    onSubmit: FirebaseService.changePassword,
                    onSuccess: () => ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(AppLocalization.get('password_changed_success')), backgroundColor: Colors.green),
                    ),
                  ),
                ),
                const Divider(height: 1),
                // لۆکەیشن GPS
                ListTile(
                  leading: const Icon(Icons.location_on_outlined, color: Color(0xFF2C7A7B)),
                  title: Text(getLocalizedText('edit_location')),
                  subtitle: Text(address, style: const TextStyle(color: Colors.grey)),
                  // دوگمەی GPS ـی ڕاستەقینە (پێشتر تەنها نووسینی دەستی هەبوو)
                  trailing: IconButton(
                    icon: const Icon(Icons.my_location, color: Color(0xFF2C7A7B)),
                    onPressed: () async {
                      final position = await getCurrentPositionOrShowError(context);
                      if (position == null || !mounted) return;
                      final manual = address.split(' | GPS:').first.split('GPS:').first.trim();
                      setState(() {
                        address = manual.isEmpty
                            ? 'GPS: ${formatPosition(position)}'
                            : '$manual | GPS: ${formatPosition(position)}';
                      });
                      _saveChanges();
                    },
                  ),
                  onTap: () => _showEditDialog(getLocalizedText('edit_location'), address, (val) => address = val),
                ),
                const Divider(height: 1),
                // نەخۆشییە درێژخایەنەکان (ئێستا دەقەکەی بەپێی زمان دەگۆڕێت)
                ListTile(
                  leading: const Icon(Icons.medical_services_outlined, color: Color(0xFF2C7A7B)),
                  title: Text(getLocalizedText('edit_diseases')),
                  subtitle: Text('${diseases.length} ${getLocalizedText('diseases_count')}', style: const TextStyle(color: Colors.grey)),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                  onTap: _showDiseasesDialog,
                ),
                const Divider(height: 1),
                // زمان
                ListTile(
                  leading: const Icon(Icons.language, color: Color(0xFF2C7A7B)),
                  title: Text(getLocalizedText('edit_language')),
                  subtitle: Text(currentLanguage == 'ku' ? 'کوردی' : (currentLanguage == 'ar' ? 'العربية' : 'English'), style: const TextStyle(color: Colors.grey)),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                  onTap: _showLanguageDialog,
                ),
              ],
            ),
          ),
          const SizedBox(height: 25),
          // پەیوەندی بە بەڕێوەبەرەوە: ڕەخنە و چات
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 2))],
            ),
            child: ListTile(
              leading: const Icon(Icons.support_agent, color: Color(0xFF2C7A7B)),
              title: Text(tr('پەیوەندی بە بەڕێوەبەر'), style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(tr('ڕەخنە و گلەیی، یان قسەکردنی ڕاستەوخۆ'), style: const TextStyle(color: Colors.grey)),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ContactManagerScreen(account: widget.account))),
            ),
          ),
          const SizedBox(height: 25),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 2))],
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.orangeAccent),
                  title: Text(getLocalizedText('logout'), style: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold)),
                  onTap: () => _showConfirmDialog(
                    'دەرچوون / Logout', 
                    'ئایا دڵنیایت لە دەرچوون؟', 
                    Colors.orangeAccent, 
                    _goHome,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_forever, color: Colors.red),
                  title: Text(getLocalizedText('delete_account'), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                  // بە پاسۆرد: ئەکاونت، فایل و داواکارییەکان لە Firebase دەسڕێنەوە
                  onTap: () => _showPasswordActionDialog(
                    title: getLocalizedText('delete_account'),
                    withNewPassword: false,
                    color: Colors.red,
                    onSubmit: (current, _) => FirebaseService.deleteOwnAccount(current),
                    onSuccess: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(AppLocalization.get('account_deleted')), backgroundColor: Colors.red),
                      );
                      _goHome();
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}