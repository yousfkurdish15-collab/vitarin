import 'package:flutter/material.dart';
import 'main.dart';
import 'catalog.dart'; // لیستی گۆڕاوی نەخۆشییەکان
import 'app_store.dart';
import 'tr.dart';
import 'file_screen.dart';
import 'patient_private_screens.dart';
import 'care_screens.dart';
import 'patient_extras.dart';
import 'firebase_service.dart';

class ProfileScreen extends StatefulWidget {
  final String name;
  final String phone;
  final String age;
  final String gender;
  final String bloodGroup;
  final String address;
  final List<String> chronicDiseases;
  final UserAccount? account; // بۆ بەشە تایبەتەکان (ئەنجامی فەحس، ڕەچەتەکان)
  final String currentLanguage; // زیادکردنی وەرگرتنی زمان بۆ ڕێکخستنی ئاراستە

  const ProfileScreen({
    super.key,
    required this.name,
    required this.phone,
    required this.age,
    required this.gender,
    required this.bloodGroup,
    required this.address,
    required this.chronicDiseases,
    required this.currentLanguage,
    this.account,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // فەنکشنێک بۆ گۆڕینی دەقە کۆنە کوردییەکان بۆ کلیلی فەرمی لە main.dart
  String _mapDiseaseToKey(String disease) {
    // نەخۆشییەکان ئێستا وەک کلیل هەڵدەگیرێن (disease_bp ...)
    if (disease.startsWith('disease_')) return disease;
    String d = disease.trim().toLowerCase();
    if (d.contains('زەخت') || d.contains('pressure')) return 'disease_bp';
    if (d.contains('شەکرە') || d.contains('diabetes')) return 'disease_diabetes';
    if (d.contains('نەخۆشی دڵ') || d.contains('heart disease')) return 'disease_heart';
    if (d.contains('جەڵتەی دڵ') || d.contains('heart attack')) return 'disease_heart_attack';
    if (d.contains('جەڵتەی مێشک') || d.contains('جەڵتەی مێشك') || d.contains('stroke')) return 'disease_stroke';
    if (d.contains('گورچیلە') || d.contains('kidney')) return 'disease_kidney';
    if (d.contains('شێرپەنجە') || d.contains('cancer')) return 'disease_cancer';
    if (d.contains('غوودە') || d.contains('غودە') || d.contains('thyroid')) return 'disease_thyroid';
    if (d == 'نەخۆشی تر' || d.contains('other')) return 'disease_other';
    return disease; // ئەگەر کلیلی خۆی بوو وەک خۆی دەمێنێت
  }

  @override
  Widget build(BuildContext context) {
    final bool isRtl = widget.currentLanguage != 'en'; // پشکنینی ئاراستەی زمان

    // ١. وەرگێڕانی ڕەگەز بەپێی کلیلەکان لە main.dart
    String localizedGender = AppLocalization.get('not_recorded');
    if (widget.gender.isNotEmpty) {
      String rawGender = widget.gender.trim().toLowerCase();
      if (rawGender.contains('female') || rawGender.contains('مێ') || rawGender.contains('أنثى')) {
        localizedGender = AppLocalization.get('female'); 
      } else if (rawGender.contains('male') || rawGender.contains('نێر') || rawGender.contains('ذكر')) {
        localizedGender = AppLocalization.get('male'); 
      } else {
        localizedGender = AppLocalization.get(rawGender);
      }
    }

    // ٢. وەرگێڕانی شار بەپێی کلیلەکانی main.dart
    String localizedCity = AppLocalization.get('not_recorded');
    if (widget.address.isNotEmpty) {
      String rawCity = widget.address.trim().toLowerCase();
      // ئەگەر ناوی شارێکی ناسراو بوو وەریدەگێڕێت، ئەگەرنا ناونیشانەکە وەک خۆی (نەک بە پیتی بچووک)
      final translated = AppLocalization.get(rawCity);
      localizedCity = translated == rawCity ? widget.address.trim() : translated;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          AppLocalization.get('profile_title'),
          style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18),
          textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20.0),
        children: [
          // وێنەی پرۆفایل (ئارەزوومەندانە)
          if (widget.account != null)
            ProfilePhotoEditor(account: widget.account!)
          else
            Center(
              child: CircleAvatar(
                radius: 55,
                backgroundColor: const Color(0xFF2C7A7B).withValues(alpha: 0.1),
                child: const Icon(Icons.person, size: 65, color: Color(0xFF2C7A7B)),
              ),
            ),
          const SizedBox(height: 15),

          // ناوی کەسەکە لە ژێر وێنەکەدا
          Center(
            child: Text(
              widget.name.isNotEmpty ? widget.name : AppLocalization.get('name'),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF2C7A7B)),
              textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
            ),
          ),
          const SizedBox(height: 25),

          // بەشە تایبەتەکان: بە پاسۆردی ئەکاونت دەکرێنەوە
          if (widget.account != null) ...[
            if (widget.account!.role == 'patient') MyDoctorsSection(patientUid: widget.account!.uid),
            PrivateSectionTile(
              icon: Icons.biotech,
              title: tr('ئەنجامی فەحسەکانم'),
              subtitle: tr('ئەنجامی ئەو فەحسانەی لە ڤیتارین کراون'),
              onOpen: () async {
                final nav = Navigator.of(context);
                if (await askAccountPassword(context)) {
                  nav.push(MaterialPageRoute(builder: (_) => PatientLabResultsScreen(account: widget.account!)));
                }
              },
            ),
            PrivateSectionTile(
              icon: Icons.receipt_long,
              title: tr('ڕەچەتە و فەحسەکانی خۆم'),
              subtitle: tr('وێنەی ڕەچەتەی پزیشک، ئەنجامی فەحسی دەرەوە و تێبینی'),
              onOpen: () async {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => FileScreen(account: widget.account!)));
              },
            ),
            const SizedBox(height: 15),
          ],

          // کارتی زانیارییەکان
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                // ناوی سیانی
                ListTile(
                  leading: const Icon(Icons.badge_outlined, color: Color(0xFF2C7A7B)),
                  title: Text(AppLocalization.get('name'), style: const TextStyle(color: Colors.grey, fontSize: 14), textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr),
                  subtitle: Text(
                    widget.name.isNotEmpty ? widget.name : AppLocalization.get('not_recorded'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                    textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),

                // ژمارە مۆبایل
                ListTile(
                  leading: const Icon(Icons.phone_outlined, color: Color(0xFF2C7A7B)),
                  title: Text(AppLocalization.get('phone_label'), style: const TextStyle(color: Colors.grey, fontSize: 14), textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr),
                  subtitle: Text(
                    widget.phone.isNotEmpty ? widget.phone : AppLocalization.get('not_recorded'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                    textDirection: TextDirection.ltr,
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),

                // تەمەن
                ListTile(
                  leading: const Icon(Icons.cake_outlined, color: Color(0xFF2C7A7B)),
                  title: Text(AppLocalization.get('age'), style: const TextStyle(color: Colors.grey, fontSize: 14), textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr),
                  subtitle: Text(
                    widget.age.isNotEmpty ? widget.age : AppLocalization.get('not_recorded'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                    textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),

                // ڕەگەز
                ListTile(
                  leading: const Icon(Icons.wc, color: Color(0xFF2C7A7B)),
                  title: Text(AppLocalization.get('gender'), style: const TextStyle(color: Colors.grey, fontSize: 14), textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr),
                  subtitle: Text(
                    localizedGender,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                    textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),

                // گرووپی خوێن
                ListTile(
                  leading: const Icon(Icons.bloodtype_outlined, color: Colors.redAccent),
                  title: Text(AppLocalization.get('blood_group'), style: const TextStyle(color: Colors.grey, fontSize: 14), textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr),
                  subtitle: Text(
                    widget.bloodGroup.isNotEmpty ? widget.bloodGroup : AppLocalization.get('not_recorded'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.redAccent),
                    textDirection: TextDirection.ltr,
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),

                // ناونیشان / شار
                ListTile(
                  leading: const Icon(Icons.location_on_outlined, color: Color(0xFF2C7A7B)),
                  title: Text(AppLocalization.get('district'), style: const TextStyle(color: Colors.grey, fontSize: 14), textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr),
                  subtitle: Text(
                    localizedCity,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                    textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 25),

          // بەشی نەخۆشییە درێژخایەنەکان (ئێستا بە تەواوی بەپێی زمان دەگۆڕێن بۆ کوردی، عەرەبی، ئینگلیزی)
          Text(
            AppLocalization.get('chronic_diseases'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2C7A7B)),
            textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: widget.chronicDiseases.isEmpty
                ? Row(
                    textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
                    children: [
                      const Icon(Icons.check_circle_outline, color: Colors.green),
                      const SizedBox(width: 10),
                      Text(
                        AppLocalization.get('no_chronic'),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.green),
                        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
                      ),
                    ],
                  )
                : Wrap(
                    spacing: 8.0,
                    runSpacing: 8.0,
                    children: widget.chronicDiseases.map((disease) {
                      String diseaseKey = _mapDiseaseToKey(disease);
                      return Chip(
                        avatar: const Icon(Icons.medical_services_outlined, size: 16, color: Color(0xFF2C7A7B)),
                        label: Text(
                          // ناو لە لیستی گۆڕاوی نەخۆشییەکان (ئەگەر بەڕێوەبەر ناوەکەی گۆڕی، لێرەش دەگۆڕێت)
                          Catalog.nameOf(Catalog.diseases, diseaseKey),
                          textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
                        ),
                        backgroundColor: const Color(0xFFE6FFFA),
                        labelStyle: const TextStyle(color: Color(0xFF2C7A7B), fontWeight: FontWeight.bold),
                      );
                    }).toList(),
                  ),
          ),
          // هەستیاری: پیشاندان و دەستکاری (لە خوار نەخۆشییە درێژخایەنەکان)
          if (widget.account != null) ...[
            const SizedBox(height: 16),
            AllergyBanner(widget.account!.allergies),
            OutlinedButton.icon(
              onPressed: _editAllergies,
              icon: const Icon(Icons.warning_amber, color: Colors.red),
              label: Text(hasAllergies(widget.account!.allergies) ? tr('دەستکاری هەستیاری') : tr('زیادکردنی هەستیاری')),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _editAllergies() async {
    final acc = widget.account!;
    final draft = Map<String, dynamic>.from(acc.allergies);
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        contentPadding: const EdgeInsets.all(8),
        content: SizedBox(width: 420, child: SingleChildScrollView(child: AllergyEditor(value: draft))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('پاشەکەوت'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final clean = cleanAllergies(draft);
      await FirebaseService.users.doc(acc.uid).update({'allergies': clean});
      setState(() => acc.allergies = clean);
      messenger.showSnackBar(SnackBar(content: Text(tr('پاشەکەوت کرا ✓')), backgroundColor: Colors.green));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
    }
  }
}