import 'package:flutter/material.dart';
import 'ui_theme.dart';
// پێشتر: import 'package:vitarin_app/main.dart' — تێکەڵکردنی package: و ڕێگای ناوخۆیی
// دوو کۆپی جیاواز لە AppLocalization دروست دەکات و گۆڕینی زمان تێکدەدات.
import 'main.dart';
import 'resident_service.dart';
import 'manager_delete.dart';
import 'app_store.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'treatment_screen.dart';
import 'patient_cases_screen.dart';

class PatientDashboardScreen extends StatefulWidget {
  final UserAccount account;

  const PatientDashboardScreen({super.key, required this.account});

  @override
  State<PatientDashboardScreen> createState() => _PatientDashboardScreenState();
}

class _PatientDashboardScreenState extends State<PatientDashboardScreen> {
  int _currentIndex = 1; // سەرەتا لەسەر داواکاری خزمەتگوزارییەکان (دوگمەی فریاکەوتنی لە سەرەوەیە)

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
    ManagerSession.on = false;
    ResidentService.listenFlag(); // دکتۆری خولاوە: شاراوە تا بەڕێوەبەر دەیکاتەوە
    final bool isRtl = currentLanguage != 'en';

    final List<Widget> screens = [
      // 0: ڕێکخستنەکان
      SettingsScreen(
        account: user,
        currentLanguage: currentLanguage,
        onUpdated: _onSettingsChanged,
      ),
      // 1: داواکاری (چارەسەر + فەحس؛ ئەنجامی فەحس لە پڕۆفایلە)
      TreatmentScreen(account: user),
      // 2: سەردانەکانم
      PatientCasesScreen(account: user),
      // 3: پڕۆفایل
      ProfileScreen(
        name: user.name,
        phone: user.phone,
        age: user.age,
        gender: user.gender,
        bloodGroup: user.bloodGroup,
        address: user.address,
        chronicDiseases: user.chronicDiseases,
        currentLanguage: currentLanguage,
        account: user,
      ),
    ];

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: IndexedStack(index: _currentIndex, children: screens),
        // شریتی خوارەوەی بەلەمی (وەک ڤێرتێکس): سپی، گۆشە خڕ، سێبەری نەرم
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [BoxShadow(color: Color(0x2410242B), blurRadius: 24, offset: Offset(0, 8))],
          ),
          clipBehavior: Clip.antiAlias,
          child: BottomNavigationBar(
          currentIndex: _currentIndex,
          selectedItemColor: VC.teal,
          unselectedItemColor: VC.muted,
          backgroundColor: Colors.white,
          elevation: 0,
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
        ),
      ),
    );
  }
}
