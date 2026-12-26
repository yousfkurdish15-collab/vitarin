import 'package:flutter/material.dart';
// پێشتر: import 'package:vitarin_app/main.dart' — تێکەڵکردنی package: و ڕێگای ناوخۆیی
// دوو کۆپی جیاواز لە AppLocalization دروست دەکات و گۆڕینی زمان تێکدەدات.
import 'main.dart';
import 'app_store.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'file_screen.dart'; // پێشتر ناوی فایلەکە File_Screen.dart بوو و import شکست دەهێنا
import 'treatment_screen.dart';
import 'laboratory_screen.dart';
import 'patient_cases_screen.dart';
import 'emergency_screens.dart';

class PatientDashboardScreen extends StatefulWidget {
  final UserAccount account;

  const PatientDashboardScreen({super.key, required this.account});

  @override
  State<PatientDashboardScreen> createState() => _PatientDashboardScreenState();
}

class _PatientDashboardScreenState extends State<PatientDashboardScreen> {
  int _currentIndex = 5; // سەرەتا لەسەر پڕۆفایل

  // پێشتر زمان هەمیشە 'ku' بوو و ئەو زمانەی لە شاشەی سەرەکی هەڵبژێردرابوو پشتگوێ دەخرا
  late String currentLanguage = AppLocalization.currentLang;

  UserAccount get user => widget.account;

  // ڕێکخستنەکان خۆیان زانیارییەکان لە Firebase نوێ دەکەنەوە؛ ئێرە تەنها شاشە نوێ دەکاتەوە
  void _onSettingsChanged(String language) {
    setState(() {
      currentLanguage = language;
      AppLocalization.currentLang = language;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isRtl = currentLanguage != 'en';

    final List<Widget> screens = [
      // 0: ڕێکخستنەکان
      SettingsScreen(
        account: user,
        currentLanguage: currentLanguage,
        onUpdated: _onSettingsChanged,
      ),
      // 1: فایلەکان
      FileScreen(account: user),
      // 2: تاقیگە
      LaboratoryScreen(account: user),
      // 3: چارەسەرەکان
      TreatmentScreen(account: user),
      // 4: سەردانەکانم (فایلی سەردانەکان، لەگەڵ بەدواداچوون)
      PatientCasesScreen(account: user),
      // 5: پڕۆفایل
      ProfileScreen(
        name: user.name,
        phone: user.phone,
        age: user.age,
        gender: user.gender,
        bloodGroup: user.bloodGroup,
        address: user.address,
        chronicDiseases: user.chronicDiseases,
        currentLanguage: currentLanguage,
      ),
    ];

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: IndexedStack(index: _currentIndex, children: screens),
        // دوگمەی سووری فریاکەوتن لە هەموو تابەکاندا دیارە
        floatingActionButton: EmergencyFab(account: user),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _currentIndex,
          selectedItemColor: const Color(0xFF2C7A7B),
          unselectedItemColor: Colors.grey,
          backgroundColor: Colors.white,
          elevation: 8,
          type: BottomNavigationBarType.fixed,
          // شەش تاب: نووسینی بچووکتر بۆ ئەوەی لە مۆبایلی بچووکدا جێی ببێتەوە
          selectedFontSize: 11,
          unselectedFontSize: 10,
          onTap: (index) => setState(() => _currentIndex = index),
          items: [
            BottomNavigationBarItem(
              icon: const Icon(Icons.settings_outlined),
              activeIcon: const Icon(Icons.settings),
              label: currentLanguage == 'ku' ? 'ڕێکخستنەکان' : (currentLanguage == 'ar' ? 'الإعدادات' : 'Settings'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.folder_open_outlined),
              activeIcon: const Icon(Icons.folder),
              label: AppLocalization.get('files_title'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.science_outlined),
              activeIcon: const Icon(Icons.science),
              label: AppLocalization.get('lab'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.medical_services_outlined),
              activeIcon: const Icon(Icons.medical_services),
              label: AppLocalization.get('treatment_label'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.assignment_outlined),
              activeIcon: const Icon(Icons.assignment),
              label: AppLocalization.get('my_visits'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.person_outline),
              activeIcon: const Icon(Icons.person),
              label: AppLocalization.get('profile_title'),
            ),
          ],
        ),
      ),
    );
  }
}
