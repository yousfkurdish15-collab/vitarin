import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart'; // ئەم فایلە بە فەرمانی `flutterfire configure` دروست دەبێت
import 'splash_screen.dart';
import 'catalog.dart';
import 'patient_register_screen.dart';
import 'staff_register_screen.dart'; 
import 'login_screen.dart'; // فایلی چوونەژوورەوە
import 'medical_background.dart';

// سیستمی زمانەکان بۆ هەرسێ زمان (کوردی، عەرەبی، ئینگلیزی)
class AppLocalization {
  // ValueNotifier بۆ ئەوەی کاتێک زمان دەگۆڕێت، ئاراستەی هەموو ئەپەکە (RTL/LTR) خۆکارانە بگۆڕێت
  static final ValueNotifier<String> language = ValueNotifier<String>('ku');
  static String get currentLang => language.value;
  static set currentLang(String value) {
    language.value = value;
    // زمانەکە بیر دەمێنێت بۆ جاری داهاتوو
    SharedPreferences.getInstance().then((p) => p.setString('lang', value)).catchError((_) => true);
  }

  static Future<void> loadSaved() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString('lang');
      if (saved == 'ku' || saved == 'ar' || saved == 'en') language.value = saved!;
    } catch (_) {}
  }

  static final Map<String, Map<String, String>> translations = {
    'ku': {
      'splash_tagline': 'کۆمەڵگەی چاودێری و تەندروستی',
      'welcome': 'بەخێربێن بۆ ڤیتارین',
      'subtitle': 'Medical Community',
      'patient_reg': 'خۆتۆمارکردنی نەخۆش',
      'staff_reg': 'خۆتۆمارکردنی ستافی تەندروستی',
      'login_text': 'چوونەژوورەوە پێشتر هەژمارت دروستکردووە؟',
      
      // دەقەکانی فۆرمی تۆمارکردنی نەخۆش
      'patient_title': 'تۆمارکردنی نەخۆش',
      'sec1': '١. زانیارییە کەسییەکان',
      'name': 'ناوی سیانی',
      'password': 'وشەی تێپەڕ (پاسۆرد)',
      'phone': 'ژمارەی مۆبایل (پێویستە)',
      'age': 'تەمەن',
      'gender': 'ڕەگەز',
      'male': 'نێر',
      'female': 'مێ',
      'sec2': '٢. زانیاری شوێن و لۆکەیشن (Location)',
      'gps': 'GPS دیاریکردنی شوێنی ئێستام بە',
      'city': 'شار',
      'district': 'گەڕەک/گەڕەکی سەرەکی',
      'house_num': 'ژمارەی خانوو/بینا',
      'floor': 'نهۆم/ژوور',
      'chronic': 'ئایا نەخۆشییەکی درێژخایەنی هەیە؟',
      'register_btn': 'تۆمارکردن و ناردنی کۆد',

      // شارەکان (بۆ ئەوەی لەگەڵ زماندا بگۆڕێن)
      'sulaymaniyah': 'سلێمانی',
      'erbil': 'هەولێر',
      'baghdad': 'بەغدا',
      'kirkuk': 'کەرکوک',
      'duhok': 'دهۆک',
      'halabja': 'هەڵەبجە',

      // نەخۆشییە درێژخایەنەکان
      'disease_bp': 'بەرزبوونی پەستانی خوێن (زەخت)',
      'disease_diabetes': 'شەکرە',
      'disease_heart': 'نەخۆشی دڵ',
      'disease_heart_attack': 'جەڵتەی دڵ',
      'disease_stroke': 'جەڵتەی مێشك',
      'disease_kidney': 'نەخۆشی گورچیلە',
      'disease_cancer': 'شێرپەنجە',
      'disease_thyroid': 'نەخۆشی غوودە',
      'disease_other': 'نەخۆشی تر',

      // دەقە تازەکانی فۆرمی ستاف
      'staff_reg_title': 'تۆمارکردنی ستافی تەندروستی',
      'role_label': 'ڕۆڵ / پلەی سەندیکا',
      'manager': 'بەڕێوبەر',
      'admin': 'ئادمین',
      'nurse': 'پەرستار',
      'doctor_specialist': 'دکتۆری پسپۆر',
      'doctor_resident': 'دکتۆری نیشتەجێ',
      'doctor_oncall': 'دکتۆری ئامادە باش',
      'lab': 'تاقیگە',
      'specialty': 'پسپۆڕی / بواری کارکردن',
      'id_card_img': 'وێنەی ناسنامە (کارت نیشتمانی)',
      'license_img': 'وێنەی مۆڵەتی کارکردن',
      'send_req_manager': 'ناردنی داواکاری بۆ بەڕێوەبەر',
      'pick_camera': 'گرتنی وێنە بە کامێرا',
      'pick_gallery': 'هەڵبژاردن لە گەلەری',
      'img_selected': 'وێنە هەڵبژێردرا ✔️',

      // دەقەکانی بەشی چوونەژوورەوە و پاسۆرد بیرچوونەوە
      'login_title': 'کردنەوەی ئەکاونت',
      'forgot_password': 'گەر پاسۆردت بیرنەماوە کلیک لێرە بکە',
      'login_btn': 'کردنەوە',
      'enter_otp': 'کۆدی پشتڕاستکردنەوە بنووسە',
      'otp_sent_whatsapp': 'کۆدێک لە ڕێگەی واتسئاپەوە بۆ ژمارەکەت نێردرا',
      'new_password': 'پاسۆردی نوێ',
      'reset_password_btn': 'گۆڕینی پاسۆرد و چوونەژوورەوە',
      'password_changed_success': 'پاسۆردەکەت بە سەرکەوتوویی گۆڕدرا!',
      'send_otp_btn': 'ناردنی کۆد له واتسئاپ',
      'verify_btn': 'پشتڕاستکردنەوە',

      // دەقە تازەکانی پرۆفایل و سیتینگ
      'profile_title': 'پڕۆفایلی من',
      'settings_title': 'ڕێکخستنەکان (Settings)',
      'blood_group': 'جۆری خوێن',
      'edit_profile_pic': 'گۆڕینی وێنەی پڕۆفایل',
      'edit_name': 'گۆڕینی ناو',
      'edit_phone': 'گۆڕینی ژمارەی مۆبایل',
      'edit_age': 'گۆڕینی تەمەن',
      'change_password': 'گۆڕینی وشەی تێپەڕ (پاسۆرد)',
      'update_location': 'نوێکردنەوەی شوێن (GPS)',
      'chronic_diseases': 'نەخۆشییە درێژخایەنەکان',
      'select_language': 'گۆڕینی زمان',
      'logout': 'دەرچوون لە ئەکاونت (Logout)',
      'delete_account': 'سڕینەوەی ئەکاونت (Delete Account)',
      'save_changes': 'پاشەکەوتکردنی گۆڕانکارییەکان',

      // کلیلە زیادکراوەکانی بەشی فایلەکان، تاقیگە و چارەسەرەکان (کوردی)
      'files_title': 'فایلەکان',
      'patient_files': 'فایلەکانی نەخۆش',
      'password_error': 'پاسۆردەکە هەڵەیە، تکایە دووبارە هەوڵ بدەوە',
      'password_request_title': 'داوای پاسۆرد',
      'password_request_desc': 'تکایە پاسۆرد داخل بکە بۆ کردنەوەی بەشی فایلەکان:',
      'password_label': 'پاسۆرد',
      'enter_password_prompt': 'تکایە پاسوۆرد بنووسە بۆ بینینی فایلەکان',
      'open_password_dialog': 'کردنەوەی پەنجەرەی پاسۆرد',
      'no_files_yet': 'هیچ فایلێک نییە، تکایە فایلێک زیاد بکە.',
      'create_new_file': 'دروستکردنی فایلی نوێ',
      'write_note_hint': 'تێبینی یان نووسین بنووسە...',
      'no_image_selected': 'هیچ وێنەیەک هەڵنەبژێردراوە',
      'take_photo_camera': 'گرتنی وێنە بە کامێرا',
      'date_time_label': 'ڕێکەوت و کات',
      'no_note_written': 'هیچ تێبینییەک نەنوسراوە',
      'laboratory_title': 'بەشی تاقیگە و پشکنین',
      'select_test_error': 'تکایە لانیکەم فەحسێک هەڵبژێرە',
      'gps_disabled_error': 'تکایە GPSـی مۆبایلەکەت هەڵبکە',
      'location_permission_denied': 'مۆڵەتی لۆکەیشن ڕەتکرایەوە',
      'request_sent_success': 'داواکاری سەرکەوتوو',
      'patient_name_label': 'ناوی نەخۆش',
      'phone_label': 'ژمارە مۆبایل',
      'age_label': 'تەمەن',
      'lab_request_sent_desc': 'داواکاری فەحسەکان لەگەڵ لۆکەیشنی GPS بە سەرکەوتوویی نێردرا بۆ بەڕێوەبەر و تاقیگە!',
      'ok_btn': 'باشە',
      'locating_gps': 'تکایە چاوەڕێ بکە، لۆکەیشن دەدۆزرێتەوە...',
      'price_label': 'نرخ',
      'send_request_btn': 'ناردنی داواکاری بۆ تاقیگە',
      'treatments_title': 'بەشی چارەسەرەکان',
      'location_permission_forever_denied': 'مۆڵەتی لۆکەیشن بە یەکجاری داخراوە، لە سێتینگ چالاکی بکەرەوە',
      'send_request_title': 'پشتڕاستکردنەوەی داواکاری',
      'treatment_label': 'چارەسەر',
      'current_gps_label': 'لۆکەیشنی GPSـی ئێستات:',
      'request_success_msg': 'داواکاری و لۆکەیشنی GPS بە سەرکەوتوویی نێردرا بۆ بەڕێوەبەر!',
      'final_send_btn': 'ناردنی کۆتایی',
      'select_location_send_btn': 'دیاریکردنی لۆکەیشن و ناردنی داواکاری',
      'error_label': 'هەڵە',
      'not_recorded': 'نەناسراو',
      'no_chronic': 'هیچ نەخۆشییەکی درێژخایەنی نییە',
      'cancel': 'پاشگەزبوونەوە',
      'save': 'پاشەکەوتکردن',
      'login_failed': 'ژمارەی مۆبایل یان پاسۆرد هەڵەیە',
      'blocked_error': 'ئەم ژمارە یان ئیمەیڵە لەلایەن بەڕێوەبەرەوە بلۆک کراوە',
      'phone_exists': 'ئەم ژمارەیە پێشتر تۆمار کراوە، تکایە بچۆ ژوورەوە',
      'fill_required': 'تکایە هەموو خانەکان پڕبکەرەوە',
      'manager_code_title': 'چوونەژوورەوەی بەڕێوەبەر',
      'manager_code_desc': 'ئیمەیڵ و پاسۆردی ئەکاونتی بەڕێوەبەر بنووسە:',
      'manager_code_error': 'ئیمەیڵ یان پاسۆرد هەڵەیە',
      'admin_login_btn': 'ئادمین',
      'admin_login_title': 'چوونەژوورەوەی ئادمین',
      'admin_code_label': 'کۆدی ئادمین',
      'admin_code_error': 'کۆدی ئادمین هەڵەیە',
      'use_admin_login': 'ئەم ئەکاونتە ئادمینە؛ لە دوگمەی «ئادمین»ەوە بچۆ ژوورەوە',
      'not_admin': 'ئەم ئەکاونتە ئادمین نییە',
      'no_tests': 'هیچ پشکنینێک بەردەست نییە',
      'gps_got': 'لۆکەیشن وەرگیرا ✔️',
      'account_deleted': 'ئەکاونتەکەت سڕایەوە',
      'files_password_hint': 'هەمان پاسۆردی ئەکاونتەکەت بنووسە',
      'not_manager': 'ئەم ئەکاونتە دەسەڵاتی بەڕێوەبەری نییە',
      'email_label': 'ئیمەیڵ',
      'network_error': 'پەیوەندی ئینتەرنێت نییە، تکایە دووبارە هەوڵ بدەوە',
      'too_many_attempts': 'هەوڵی زۆر درا، تکایە کەمێک چاوەڕێ بکە',
      'not_found_error': 'ئەم ئەکاونتە بوونی نییە یان سڕاوەتەوە',
      'staff_pending': 'داواکارییەکەت هێشتا لەلایەن بەڕێوەبەرەوە پەسەند نەکراوە',
      'staff_approved': 'ئەکاونتەکەت پەسەند کراوە. بەشی ستاف بەم زووانە لە ئەپدا زیاد دەکرێت',
      'generic_error': 'هەڵەیەک ڕوویدا، تکایە دووبارە هەوڵ بدەوە',
      'image_too_big': 'وێنەکە زۆر گەورەیە، تکایە وێنەیەکی تر هەڵبژێرە',
      'current_password': 'پاسۆردی ئێستا',
      'phone_locked': 'ژمارەی مۆبایل ناسنامەی چوونەژوورەوەیە و ناگۆڕدرێت',
      'confirm_with_password': 'بۆ دڵنیابوونەوە پاسۆردەکەت بنووسە',
      'case_file_title': 'فایلی سەردان',
      'created_label': 'بەروار',
      'days_label': 'ڕۆژ',
      'delete_keeps_records': 'تێبینی: بەپێی یاسای هەڵگرتنی فایلە پزیشکییەکان، فایل و سەردانەکانت بۆ ماوەی ٣ ساڵ هەڵدەگیرێن.',
      'doctor_label': 'دکتۆر',
      'follow_up_label': 'بەدواداچوون',
      'follow_up_none': 'بەدواداچوون پێویست نییە',
      'hide_file_btn': 'لابردن',
      'hide_file_title': 'لابردنی فایل',
      'hide_file_desc': 'فایلەکە لە لیستەکەت لادەبرێت، بەڵام بۆ ماوەی ٣ ساڵ لە ئەرشیفی پزیشکیدا هەڵدەگیرێت.',
      'location_label': 'ناونیشان و GPS',
      'my_visits': 'سەردانەکانم',
      'no_cases': 'هێشتا هیچ داواکارییەکت نەناردووە.',
      'no_treatments': 'ئێستا هیچ چارەسەرێک بەردەست نییە',
      'no_visits_yet': 'هێشتا هیچ سەردانێک نەکراوە',
      'retention_note': 'فایلی سەردانەکانت بۆ ماوەی ٣ ساڵ هەڵدەگیرێن.',
      'staff_label': 'ستاف',
      'visit_cancelled': 'هەڵوەشێنرایەوە',
      'visit_closed': 'تەواوبوو',
      'visit_day': 'سەردانی ژمارە',
      'visit_note': 'تێبینی',
      'visit_open': 'لە کاردایە',
      'visits_label': 'سەردانەکان',
      'case_status_new': 'چاوەڕێی ناردنی ستاف',
      'case_status_assigned': 'ستاف نێردرا',
      'case_status_followUp': 'بەدواداچوون',
      'case_status_closed': 'داخراو',
      'age_min_error': 'تەمەن دەبێت لانیکەم ١٤ ساڵ بێت',
      'choose_services_hint': 'دەتوانیت چەند خزمەتگوزارییەک پێکەوە هەڵبژێریت',
      'chronic_question_error': 'تکایە دیاری بکە نەخۆشی درێژخایەنت هەیە یان نا',
      'chronic_select_error': 'تکایە لانیکەم یەک نەخۆشی هەڵبژێرە یان لە «تر» بینووسە',
      'email_invalid': 'ئیمەیڵەکە دروست نییە',
      'email_optional': 'ئیمەیڵ (ئارەزوومەندانە)',
      'cooldown_error': 'ئەکاونتێک بەم ژمارەیە یان ئیمەیڵە تازە سڕاوەتەوە. دەتوانیت دوای ٢٤ کاتژمێر دووبارە تۆمار بکەیت. کاتی ماوە:',
      'email_verified_ok': 'ئیمەیڵەکەت پشتڕاست کرایەوە ✅ ئێستا دەتوانیت بە ئیمەیڵ بچیتە ژوورەوە',
      'email_verify_failed': 'لینکەکە کار ناکات یان بەسەرچووە؛ بە ئیمەیڵ هەوڵی چوونەژوورەوە بدە بۆ لینکێکی نوێ',
      'sms_title': 'کۆدی پشتڕاستکردنەوە',
      'sms_sent': 'کۆدێکی ٦ ژمارەیی بە SMS نێردرا بۆ:',
      'sms_confirm': 'پشتڕاستکردنەوە',
      'sms_wrong_code': 'کۆدەکە هەڵەیە، دووبارە بینووسەوە',
      'sms_send_failed': 'ناردنی کۆد سەرکەوتوو نەبوو',
      'sms_quota': 'سنووری ناردنی کۆد بۆ ئەمڕۆ تەواو بووە، تکایە دواتر هەوڵ بدەوە',
      'phoneError': 'ژمارەی مۆبایل دروست نییە (07xxxxxxxxx)',
      'phone_not_verified': 'ژمارەکە پشتڕاست نەکرایەوە',
      'email_verify_sent': 'لینکی پشتڕاستکردنەوە نێردرا بۆ ئیمەیڵەکەت؛ بیکەرەوە بۆ ئەوەی بتوانیت بە ئیمەیڵیش بچیتە ژوورەوە',
      'email_not_verified': 'سەرەتا ئیمەیڵەکەت پشتڕاست بکەرەوە. لینکێکی نوێ نێردرا بۆ ئیمەیڵەکەت (سەیری Spam یش بکە)',
      'forgot_title': 'گۆڕینی پاسۆرد',
      'password_rules': 'پاسۆرد دەبێت لانیکەم ٦ پیت بێت و پیت و ژمارەی تێدابێت',
      'send_code': 'ناردنی کۆد',
      'password_changed': 'پاسۆرد گۆڕدرا، ئێستا بچۆ ژوورەوە',
      'phone_or_email': 'ژمارەی مۆبایل یان ئیمەیڵ',
      'email_exists': 'ئەم ئیمەیڵە پێشتر تۆمار کراوە',
      'lab_results_label': 'ئەنجامی تاقیگە',
      'lab_results_ready': 'ئەنجامی تاقیگەکەت ئامادەیە',
      'lab_status_requested': 'داواکراوە',
      'lab_status_manager_review': 'لە پێداچوونەوەی بەڕێوەبەردایە',
      'lab_status_approved_for_lab': 'نێردرا بۆ تاقیگە',
      'lab_status_results_received': 'ئەنجام گەیشت',
      'lab_status_result_approved': 'ئەنجام پەسەندکرا',
      'lab_status_released': 'ئەنجام نێردرا بۆ نەخۆش',
      'lab_tests_label': 'فەحسەکان',
      'last_vitals_label': 'دوایین نیشانە ژیانییەکان',
      'medications_label': 'دەرمانەکان',
      'no': 'نەخێر',
      'yes': 'بەڵێ',
      'no_notifications': 'هیچ ئاگادارکردنەوەیەک نییە',
      'notifications_title': 'ئاگادارکردنەوەکان',
      'other_disease_note': 'نەخۆشییەکی تر (بنووسە)',
      'pick_day': 'ڕۆژ هەڵبژێرە',
      'pick_hour': 'کاتژمێر',
      'procedures_label': 'کردارەکان',
      'profile_photo_optional': 'وێنەی پرۆفایل (ئارەزوومەندانە)',
      'ready_at_label': 'ئامادە دەبێت لە',
      'requested_time_label': 'کاتی داواکراو',
      'select_date_time_error': 'تکایە ڕۆژ و کاتژمێر هەڵبژێرە',
      'select_service_error': 'تکایە لانیکەم یەک خزمەتگوزاری هەڵبژێرە',
      'visit_auto_rejected': 'ڕەتکرایەوە ئۆتۆماتیکی (٢٠ خولەک تێپەڕی)',
      'visit_rejected': 'ستاف ڕەتیکردەوە',
      'vitals_label': 'نیشانە ژیانییەکان',
    },
    'ar': {
      'splash_tagline': 'مجتمع الرعاية والصحة',
      'welcome': 'أهلاً بك في فيتارين',
      'subtitle': 'Medical Community',
      'patient_reg': 'تسجيل مريض',
      'staff_reg': 'تسجيل الطاقم الطبي',
      'login_text': 'هل لديك حساب مسبقاً؟ تسجيل الدخول',
      'send_otp_btn': 'إرسال الرمز عبر الواتساب',
      'verify_btn': 'تأكيد الرمز',
      
      // دەقەکانی فۆرمی تۆمارکردنی نەخۆش بە عەرەبی
      'patient_title': 'تسجيل مريض',
      'sec1': '١. المعلومات الشخصية',
      'name': 'الاسم الثلاثي',
      'password': 'كلمة المرور',
      'phone': 'رقم الهاتف (مطلوب)',
      'age': 'العمر',
      'gender': 'الجنس',
      'male': 'ذكر',
      'female': 'أنثى',
      'sec2': '٢. معلومات الموقع (Location)',
      'gps': 'تحديد الموقع الحالي عبر GPS',
      'city': 'المدينة',
      'district': 'المنطقة / الحي',
      'house_num': 'رقم المنزل / المبنى',
      'floor': 'الطابق / الغرفة',
      'chronic': 'هل يعاني من أمراض مزمنة؟',
      'register_btn': 'التسجيل وإرسال الرمز',

      // المدن بالعربية
      'sulaymaniyah': 'السليمانية',
      'erbil': 'أربيل',
      'baghdad': 'بغداد',
      'kirkuk': 'كركوك',
      'duhok': 'دهوك',
      'halabja': 'حلبجة',

      // الأمراض المزمنة
      'disease_bp': 'ارتفاع ضغط الدم',
      'disease_diabetes': 'السكري',
      'disease_heart': 'أمراض القلب',
      'disease_heart_attack': 'نوبة قلبية',
      'disease_stroke': 'سكتة دماغية',
      'disease_kidney': 'أمراض الكلى',
      'disease_cancer': 'السرطان',
      'disease_thyroid': 'أمراض الغدة',
      'disease_other': 'مرض آخر',

      // النصوص الجديدة لفريق العمل
      'staff_reg_title': 'تسجيل الطاقم الطبي',
      'role_label': 'الرتبة / الصفة النقابية',
      'manager': 'مدير',
      'admin': 'أدمن',
      'nurse': 'ممرض/ة',
      'doctor_specialist': 'طبيب أخصائي',
      'doctor_resident': 'طبيب مقيم',
      'doctor_oncall': 'طبيب خفر',
      'lab': 'المختبر',
      'specialty': 'التخصص / مجال العمل',
      'id_card_img': 'صورة الهوية (البطاقة الوطنية)',
      'license_img': 'صورة ترخيص العمل',
      'send_req_manager': 'إرسال الطلب إلى المدير',
      'pick_camera': 'التقاط صورة بالكاميرا',
      'pick_gallery': 'معرض الصور',
      'img_selected': 'تم اختيار الصورة ✔️',

      // نصوص تسجيل الدخول واستعادة كلمة المرور
      'login_title': 'تسجيل الدخول',
      'forgot_password': 'إذا نسيت كلمة المرور انقر هنا',
      'login_btn': 'دخول',
      'enter_otp': 'أدخل رمز التحقق',
      'otp_sent_whatsapp': 'تم إرسال رمز التحقق عبر الواتساب إلى رقمك',
      'new_password': 'كلمة المرور الجديدة',
      'reset_password_btn': 'تغيير كلمة المرور والدخول',
      'password_changed_success': 'تم تغيير كلمة المرور بنجاح!',

      // نصوص الملف الشخصي والإعدادات
      'profile_title': 'الملف الشخصي',
      'settings_title': 'الإعدادات',
      'blood_group': 'فصيلة الدم',
      'edit_profile_pic': 'تغيير الصورة الشخصية',
      'edit_name': 'تعديل الاسم',
      'edit_phone': 'تعديل رقم الهاتف',
      'edit_age': 'تعديل العمر',
      'change_password': 'تغيير كلمة المرور',
      'update_location': 'تحديث الموقع (GPS)',
      'chronic_diseases': 'الأمراض المزمنة',
      'select_language': 'تغيير اللغة',
      'logout': 'تسجيل الخروج',
      'delete_account': 'حذف الحساب',
      'save_changes': 'حفظ التغييرات',

      // کلیلە زیادکراوەکانی بەشی فایلەکان، تاقیگە و چارەسەرەکان (عەرەبی)
      'files_title': 'الملفات',
      'patient_files': 'ملفات المريض',
      'password_error': 'كلمة المرور غير صحيحة، يرجى المحاولة مرة أخرى',
      'password_request_title': 'طلب كلمة المرور',
      'password_request_desc': 'الرجاء إدخال كلمة المرور لفتح قسم الملفات:',
      'password_label': 'كلمة المرور',
      'enter_password_prompt': 'الرجاء إدخال كلمة المرور لعرض الملفات',
      'open_password_dialog': 'فتح نافذة كلمة المرور',
      'no_files_yet': 'لا توجد ملفات، يرجى إضافة ملف.',
      'create_new_file': 'إنشاء ملف جديد',
      'write_note_hint': 'اكتب ملاحظة أو نصاً...',
      'no_image_selected': 'لم يتم تحديد أي صورة',
      'take_photo_camera': 'التقاط صورة بالكاميرا',
      'date_time_label': 'التاريخ والوقت',
      'no_note_written': 'لم يتم كتابة أي ملاحظة',
      'laboratory_title': 'قسم المختبر والفحوصات',
      'select_test_error': 'يرجى اختيار فحص واحد على الأقل',
      'gps_disabled_error': 'يرجى تفعيل خدمة الموقع GPS',
      'location_permission_denied': 'تم رفض إذن الموقع',
      'request_sent_success': 'تم الطلب بنجاح',
      'patient_name_label': 'اسم المريض',
      'phone_label': 'رقم الهاتف',
      'age_label': 'العمر',
      'lab_request_sent_desc': 'تم إرسال فحوصات المختبر مع موقع GPS بنجاح إلى المدير والمختبر!',
      'ok_btn': 'حسناً',
      'locating_gps': 'يرجى الانتظار، جاري تحديد الموقع...',
      'price_label': 'السعر',
      'send_request_btn': 'إرسال الطلب إلى المختبر',
      'treatments_title': 'قسم العلاجات',
      'location_permission_forever_denied': 'تم رفض إذن الموقع بشكل دائم، يرجى تفعيله من الإعدادات',
      'send_request_title': 'تأكيد الطلب',
      'treatment_label': 'العلاج',
      'current_gps_label': 'موقع GPS الحالي الخاص بك:',
      'request_success_msg': 'تم إرسال الطلب وموقع GPS بنجاح إلى المدير!',
      'final_send_btn': 'الإرسال النهائي',
      'select_location_send_btn': 'تحديد الموقع وإرسال الطلب',
      'error_label': 'خطأ',
      'not_recorded': 'غير معروف',
      'no_chronic': 'لا توجد أمراض مزمنة',
      'cancel': 'إلغاء',
      'save': 'حفظ',
      'login_failed': 'رقم الهاتف أو كلمة المرور غير صحيحة',
      'blocked_error': 'تم حظر هذا الرقم أو البريد الإلكتروني من قبل المدير',
      'phone_exists': 'هذا الرقم مسجل مسبقاً، يرجى تسجيل الدخول',
      'fill_required': 'يرجى ملء جميع الحقول',
      'manager_code_title': 'دخول المدير',
      'manager_code_desc': 'أدخل البريد الإلكتروني وكلمة مرور حساب المدير:',
      'manager_code_error': 'البريد الإلكتروني أو كلمة المرور غير صحيحة',
      'admin_login_btn': 'المشرف',
      'admin_login_title': 'دخول المشرف',
      'admin_code_label': 'رمز المشرف',
      'admin_code_error': 'رمز المشرف غير صحيح',
      'use_admin_login': 'هذا حساب مشرف؛ ادخل من زر «المشرف»',
      'not_admin': 'هذا الحساب ليس مشرفاً',
      'no_tests': 'لا توجد فحوصات متاحة',
      'gps_got': 'تم تحديد الموقع ✔️',
      'account_deleted': 'تم حذف حسابك',
      'files_password_hint': 'أدخل كلمة مرور حسابك نفسها',
      'not_manager': 'هذا الحساب لا يملك صلاحية المدير',
      'email_label': 'البريد الإلكتروني',
      'network_error': 'لا يوجد اتصال بالإنترنت، يرجى المحاولة مرة أخرى',
      'too_many_attempts': 'محاولات كثيرة، يرجى الانتظار قليلاً',
      'not_found_error': 'هذا الحساب غير موجود أو تم حذفه',
      'staff_pending': 'طلبك لم تتم الموافقة عليه من قبل المدير بعد',
      'staff_approved': 'تمت الموافقة على حسابك. سيتم إضافة قسم الكادر في التطبيق قريباً',
      'generic_error': 'حدث خطأ، يرجى المحاولة مرة أخرى',
      'image_too_big': 'الصورة كبيرة جداً، يرجى اختيار صورة أخرى',
      'current_password': 'كلمة المرور الحالية',
      'phone_locked': 'رقم الهاتف هو هوية الدخول ولا يمكن تغييره',
      'confirm_with_password': 'أدخل كلمة المرور للتأكيد',
      'case_file_title': 'ملف الزيارة',
      'created_label': 'التاريخ',
      'days_label': 'يوم',
      'delete_keeps_records': 'ملاحظة: وفقاً لقواعد حفظ السجلات الطبية، تُحفظ ملفاتك وزياراتك لمدة ٣ سنوات.',
      'doctor_label': 'الطبيب',
      'follow_up_label': 'المتابعة',
      'follow_up_none': 'لا حاجة للمتابعة',
      'hide_file_btn': 'إزالة',
      'hide_file_title': 'إزالة الملف',
      'hide_file_desc': 'سيُزال الملف من قائمتك، لكنه يُحفظ في الأرشيف الطبي لمدة ٣ سنوات.',
      'location_label': 'العنوان و GPS',
      'my_visits': 'زياراتي',
      'no_cases': 'لم ترسل أي طلب بعد.',
      'no_treatments': 'لا توجد علاجات متاحة حالياً',
      'no_visits_yet': 'لم تتم أي زيارة بعد',
      'retention_note': 'تُحفظ ملفات زياراتك لمدة ٣ سنوات.',
      'staff_label': 'الكادر',
      'visit_cancelled': 'أُلغيت',
      'visit_closed': 'اكتملت',
      'visit_day': 'الزيارة رقم',
      'visit_note': 'ملاحظة',
      'visit_open': 'قيد التنفيذ',
      'visits_label': 'الزيارات',
      'case_status_new': 'بانتظار إرسال الكادر',
      'case_status_assigned': 'تم إرسال الكادر',
      'case_status_followUp': 'متابعة',
      'case_status_closed': 'مغلق',
      'age_min_error': 'يجب أن يكون العمر ١٤ سنة على الأقل',
      'choose_services_hint': 'يمكنك اختيار أكثر من خدمة',
      'chronic_question_error': 'يرجى تحديد هل لديك مرض مزمن',
      'chronic_select_error': 'يرجى اختيار مرض واحد على الأقل أو كتابته في «أخرى»',
      'email_invalid': 'البريد الإلكتروني غير صحيح',
      'email_optional': 'البريد الإلكتروني (اختياري)',
      'cooldown_error': 'تم حذف حساب بهذا الرقم أو البريد مؤخراً. يمكنك التسجيل مجدداً بعد ٢٤ ساعة. الوقت المتبقي:',
      'email_verified_ok': 'تم تأكيد بريدك الإلكتروني ✅ يمكنك الآن الدخول بالبريد',
      'email_verify_failed': 'الرابط غير صالح أو منتهي؛ حاول الدخول بالبريد للحصول على رابط جديد',
      'sms_title': 'رمز التحقق',
      'sms_sent': 'تم إرسال رمز من ٦ أرقام عبر SMS إلى:',
      'sms_confirm': 'تأكيد',
      'sms_wrong_code': 'الرمز غير صحيح، أعد كتابته',
      'sms_send_failed': 'فشل إرسال الرمز',
      'sms_quota': 'تم بلوغ حد إرسال الرموز لهذا اليوم، حاول لاحقاً',
      'phoneError': 'رقم الهاتف غير صحيح (07xxxxxxxxx)',
      'phone_not_verified': 'لم يتم التحقق من الرقم',
      'email_verify_sent': 'تم إرسال رابط التحقق إلى بريدك؛ افتحه لتتمكن من الدخول بالبريد أيضاً',
      'email_not_verified': 'يرجى تأكيد بريدك الإلكتروني أولاً. تم إرسال رابط جديد (تحقق من Spam أيضاً)',
      'forgot_title': 'تغيير كلمة المرور',
      'password_rules': 'كلمة المرور ٦ أحرف على الأقل وتحتوي على حروف وأرقام',
      'send_code': 'إرسال الرمز',
      'password_changed': 'تم تغيير كلمة المرور، سجّل الدخول الآن',
      'phone_or_email': 'رقم الهاتف أو البريد الإلكتروني',
      'email_exists': 'هذا البريد الإلكتروني مسجل مسبقاً',
      'lab_results_label': 'نتائج المختبر',
      'lab_results_ready': 'نتائج فحوصاتك جاهزة',
      'lab_status_requested': 'تم الطلب',
      'lab_status_manager_review': 'قيد مراجعة المدير',
      'lab_status_approved_for_lab': 'أُرسلت إلى المختبر',
      'lab_status_results_received': 'وصلت النتائج',
      'lab_status_result_approved': 'تمت الموافقة على النتائج',
      'lab_status_released': 'أُرسلت النتائج للمريض',
      'lab_tests_label': 'الفحوصات',
      'last_vitals_label': 'آخر العلامات الحيوية',
      'medications_label': 'الأدوية',
      'no': 'لا',
      'yes': 'نعم',
      'no_notifications': 'لا توجد إشعارات',
      'notifications_title': 'الإشعارات',
      'other_disease_note': 'مرض آخر (اكتبه)',
      'pick_day': 'اختر اليوم',
      'pick_hour': 'الساعة',
      'procedures_label': 'الإجراءات',
      'profile_photo_optional': 'صورة الملف (اختياري)',
      'ready_at_label': 'جاهز في',
      'requested_time_label': 'الوقت المطلوب',
      'select_date_time_error': 'يرجى اختيار اليوم والساعة',
      'select_service_error': 'يرجى اختيار خدمة واحدة على الأقل',
      'visit_auto_rejected': 'رُفض تلقائياً (مرت ٢٠ دقيقة)',
      'visit_rejected': 'رفضها الكادر',
      'vitals_label': 'العلامات الحيوية',
    },
    'en': {
      'splash_tagline': 'Care & Health Community',
      'welcome': 'Welcome to Vitarin',
      'subtitle': 'Medical Community',
      'patient_reg': 'Patient Registration',
      'staff_reg': 'Medical Staff Registration',
      'login_text': 'Already have an account? Log in',
      'send_otp_btn': 'Send Code via WhatsApp',
      'verify_btn': 'Verify Code', 
      
      // دەقەکانی فۆرمی تۆمارکردنی نەخۆش بە ئینگلیزی
      'patient_title': 'Patient Registration',
      'sec1': '1. Personal Information',
      'name': 'Full Name',
      'password': 'Password',
      'phone': 'Phone Number (Required)',
      'age': 'Age',
      'gender': 'Gender',
      'male': 'Male',
      'female': 'Female',
      'sec2': '2. Location Information',
      'gps': 'Get Current Location via GPS',
      'city': 'City',
      'district': 'District',
      'house_num': 'House/Building No.',
      'floor': 'Floor/Room',
      'chronic': 'Does the patient have chronic diseases?',
      'register_btn': 'Register & Send Code',

      // Cities in English
      'sulaymaniyah': 'Sulaymaniyah',
      'erbil': 'Erbil',
      'baghdad': 'Baghdad',
      'kirkuk': 'Kirkuk',
      'duhok': 'Duhok',
      'halabja': 'Halabja',

      // Chronic Diseases
      'disease_bp': 'High Blood Pressure',
      'disease_diabetes': 'Diabetes',
      'disease_heart': 'Heart Disease',
      'disease_heart_attack': 'Heart Attack',
      'disease_stroke': 'Stroke',
      'disease_kidney': 'Kidney Disease',
      'disease_cancer': 'Cancer',
      'disease_thyroid': 'Thyroid Disease',
      'disease_other': 'Other Disease',

      // New Staff Form Texts
      'staff_reg_title': 'Medical Staff Registration',
      'role_label': 'Role / Title',
      'manager': 'Manager',
      'admin': 'Admin',
      'nurse': 'Nurse',
      'doctor_specialist': 'Specialist Doctor',
      'doctor_resident': 'Resident Doctor',
      'doctor_oncall': 'On-Call Doctor',
      'lab': 'Laboratory',
      'specialty': 'Specialty / Field of Work',
      'id_card_img': 'National ID Card Photo',
      'license_img': 'Work License Photo',
      'send_req_manager': 'Send Request to Manager',
      'pick_camera': 'Take Photo with Camera',
      'pick_gallery': 'Choose from Gallery',
      'img_selected': 'Image Selected ✔️',

      // Login & Forgot Password Texts
      'login_title': 'Account Login',
      'forgot_password': 'Forgot your password? Click here',
      'login_btn': 'Login',
      'enter_otp': 'Enter Verification Code',
      'otp_sent_whatsapp': 'A verification code was sent via WhatsApp to your number',
      'new_password': 'New password',
      'reset_password_btn': 'Reset Password & Login',
      'password_changed_success': 'Password changed successfully!',

      // Profile & Settings Texts
      'profile_title': 'My Profile',
      'settings_title': 'Settings',
      'blood_group': 'Blood Group',
      'edit_profile_pic': 'Change Profile Picture',
      'edit_name': 'Edit Name',
      'edit_phone': 'Edit Phone Number',
      'edit_age': 'Edit Age',
      'change_password': 'Change Password',
      'update_location': 'Update Location (GPS)',
      'chronic_diseases': 'Chronic Diseases',
      'select_language': 'Change Language',
      'logout': 'Logout',
      'delete_account': 'Delete Account',
      'save_changes': 'Save Changes',

      // کلیلە زیادکراوەکانی بەشی فایلەکان، تاقیگە و چارەسەرەکان (ئینگلیزی)
      'files_title': 'Files',
      'patient_files': 'Patient Files',
      'password_error': 'Incorrect password, please try again',
      'password_request_title': 'Password Required',
      'password_request_desc': 'Please enter the password to open the files section:',
      'password_label': 'Password',
      'enter_password_prompt': 'Please enter the password to view files',
      'open_password_dialog': 'Open Password Dialog',
      'no_files_yet': 'No files yet, please add a file.',
      'create_new_file': 'Create New File',
      'write_note_hint': 'Write a note or text...',
      'no_image_selected': 'No image selected',
      'take_photo_camera': 'Take Photo with Camera',
      'date_time_label': 'Date & Time',
      'no_note_written': 'No note written',
      'laboratory_title': 'Laboratory & Tests Section',
      'select_test_error': 'Please select at least one test',
      'gps_disabled_error': 'Please enable mobile GPS',
      'location_permission_denied': 'Location permission denied',
      'request_sent_success': 'Request Successful',
      'patient_name_label': 'Patient Name',
      'phone_label': 'Phone Number',
      'age_label': 'Age',
      'lab_request_sent_desc': 'Lab tests and GPS location successfully sent to manager and laboratory!',
      'ok_btn': 'OK',
      'locating_gps': 'Please wait, locating GPS...',
      'price_label': 'Price',
      'send_request_btn': 'Send Request to Laboratory',
      'treatments_title': 'Treatments Section',
      'location_permission_forever_denied': 'Location permissions are permanently denied, enable them in settings',
      'send_request_title': 'Confirm Request',
      'treatment_label': 'Treatment',
      'current_gps_label': 'Your current GPS location:',
      'request_success_msg': 'Request and GPS location successfully sent to manager!',
      'final_send_btn': 'Final Send',
      'select_location_send_btn': 'Select Location and Send Request',
      'error_label': 'Error',
      'not_recorded': 'Not recorded',
      'no_chronic': 'No chronic diseases',
      'cancel': 'Cancel',
      'save': 'Save',
      'login_failed': 'Wrong phone number or password',
      'blocked_error': 'This phone number or email has been blocked by the manager',
      'phone_exists': 'This number is already registered, please log in',
      'fill_required': 'Please fill in all fields',
      'manager_code_title': 'Manager Login',
      'manager_code_desc': 'Enter the manager account email and password:',
      'manager_code_error': 'Wrong email or password',
      'admin_login_btn': 'Admin',
      'admin_login_title': 'Admin Login',
      'admin_code_label': 'Admin code',
      'admin_code_error': 'Wrong admin code',
      'use_admin_login': 'This is an admin account; use the "Admin" button',
      'not_admin': 'This account is not an admin',
      'no_tests': 'No tests available',
      'gps_got': 'Location received ✔️',
      'account_deleted': 'Your account was deleted',
      'files_password_hint': 'Enter your account password',
      'not_manager': 'This account does not have manager access',
      'email_label': 'Email',
      'network_error': 'No internet connection, please try again',
      'too_many_attempts': 'Too many attempts, please wait a moment',
      'not_found_error': 'This account does not exist or was deleted',
      'staff_pending': 'Your request has not been approved by the manager yet',
      'staff_approved': 'Your account is approved. The staff section will be added to the app soon',
      'generic_error': 'Something went wrong, please try again',
      'image_too_big': 'The image is too large, please choose another one',
      'current_password': 'Current password',
      'phone_locked': 'The phone number is your login ID and cannot be changed',
      'confirm_with_password': 'Enter your password to confirm',
      'case_file_title': 'Visit File',
      'created_label': 'Date',
      'days_label': 'days',
      'delete_keeps_records': 'Note: under medical record retention, your files and visits are kept for 3 years.',
      'doctor_label': 'Doctor',
      'follow_up_label': 'Follow-up',
      'follow_up_none': 'No follow-up needed',
      'hide_file_btn': 'Remove',
      'hide_file_title': 'Remove file',
      'hide_file_desc': 'The file will be removed from your list, but kept in the medical archive for 3 years.',
      'location_label': 'Address & GPS',
      'my_visits': 'My Visits',
      'no_cases': 'You have not sent any request yet.',
      'no_treatments': 'No treatments are available right now',
      'no_visits_yet': 'No visits yet',
      'retention_note': 'Your visit files are kept for 3 years.',
      'staff_label': 'Staff',
      'visit_cancelled': 'Cancelled',
      'visit_closed': 'Completed',
      'visit_day': 'Visit',
      'visit_note': 'Note',
      'visit_open': 'In progress',
      'visits_label': 'Visits',
      'case_status_new': 'Waiting for staff',
      'case_status_assigned': 'Staff sent',
      'case_status_followUp': 'Follow-up',
      'case_status_closed': 'Closed',
      'age_min_error': 'Age must be at least 14',
      'choose_services_hint': 'You can choose several services',
      'chronic_question_error': 'Please say whether you have a chronic disease',
      'chronic_select_error': 'Select at least one disease or write it under "Other"',
      'email_invalid': 'Invalid email',
      'email_optional': 'Email (optional)',
      'cooldown_error': 'An account with this number or email was deleted recently. You can register again after 24 hours. Time left:',
      'email_verified_ok': 'Your email is verified ✅ You can now log in with email',
      'email_verify_failed': 'The link is invalid or expired; try logging in with email to get a new link',
      'sms_title': 'Verification code',
      'sms_sent': 'A 6-digit code was sent by SMS to:',
      'sms_confirm': 'Verify',
      'sms_wrong_code': 'Wrong code, please type it again',
      'sms_send_failed': 'Could not send the code',
      'sms_quota': 'Today\'s code limit has been reached, please try later',
      'phoneError': 'Invalid phone number (07xxxxxxxxx)',
      'phone_not_verified': 'The phone number was not verified',
      'email_verify_sent': 'A verification link was sent to your email; open it to log in with email too',
      'email_not_verified': 'Please verify your email first. A new link was sent (check Spam too)',
      'forgot_title': 'Change password',
      'password_rules': 'Password must be at least 6 characters with letters and numbers',
      'send_code': 'Send code',
      'password_changed': 'Password changed, please log in now',
      'phone_or_email': 'Phone number or email',
      'email_exists': 'This email is already registered',
      'lab_results_label': 'Lab results',
      'lab_results_ready': 'Your lab results are ready',
      'lab_status_requested': 'Requested',
      'lab_status_manager_review': 'Manager review',
      'lab_status_approved_for_lab': 'Sent to lab',
      'lab_status_results_received': 'Results received',
      'lab_status_result_approved': 'Results approved',
      'lab_status_released': 'Released to patient',
      'lab_tests_label': 'Tests',
      'last_vitals_label': 'Latest vital signs',
      'medications_label': 'Medications',
      'no': 'No',
      'yes': 'Yes',
      'no_notifications': 'No notifications',
      'notifications_title': 'Notifications',
      'other_disease_note': 'Other disease (write it)',
      'pick_day': 'Pick a day',
      'pick_hour': 'Hour',
      'procedures_label': 'Procedures',
      'profile_photo_optional': 'Profile photo (optional)',
      'ready_at_label': 'Ready at',
      'requested_time_label': 'Requested time',
      'select_date_time_error': 'Please pick day and hour',
      'select_service_error': 'Select at least one service',
      'visit_auto_rejected': 'Auto-rejected (20 min passed)',
      'visit_rejected': 'Rejected by staff',
      'vitals_label': 'Vital signs',
    },
  };

  static String get(String key) {
    return translations[currentLang]?[key] ?? key;
  }
}

Future<void> _preload(String asset) {
  final done = Completer<void>();
  final stream = AssetImage(asset).resolve(ImageConfiguration.empty);
  late final ImageStreamListener l;
  l = ImageStreamListener((_, __) {
    if (!done.isCompleted) done.complete();
    stream.removeListener(l);
  }, onError: (_, __) {
    if (!done.isCompleted) done.complete();
  });
  stream.addListener(l);
  return done.future.timeout(const Duration(seconds: 6), onTimeout: () {});
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    // ئەندرۆید: ئەپەکە هەموو شاشەکە دەگرێت، شریتی سەرەوە و خوارەوە ڕوونن (نەک شین)
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
    ));
  }
  // لۆگۆکانی پەڕەی سەرەتا پێشوەختە ئامادە دەکرێن، بۆ ئەوەی لە ناکاو دەرنەکەون
  await Future.wait([
    Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
    _preload('assets/images/logo_leaves.png'),
    _preload('assets/images/logo_word.png'),
  ]);
  Catalog.start(); // گوێگرتن لە لیستە گۆڕاوەکان (چارەسەر، نەخۆشی، ...)
  await AppLocalization.loadSaved();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppLocalization.language,
      builder: (context, lang, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Vitarin',
        theme: ThemeData(
          // هەمان فۆنتی ئەپی ڤێرتێکس: Manrope (لاتینی و ژمارە) + Noto Sans Arabic (کوردی و عەرەبی)
          fontFamily: 'Manrope',
          fontFamilyFallback: const ['NotoSansArabic'],
          colorSchemeSeed: const Color(0xFF2C7A7B),
          useMaterial3: true,
          // نووسین و ئایکۆنی سپی لەسەر هەموو AppBar ـە سەوزەکان
          appBarTheme: const AppBarTheme(foregroundColor: Colors.white),
        ),
        home: const SplashScreen(),
        // کوردی و عەرەبی لە ڕاستەوە بۆ چەپ، ئینگلیزی لە چەپەوە بۆ ڕاست - بۆ هەموو شاشە و دیالۆگەکان
        builder: (context, child) => Directionality(
          textDirection: lang == 'en' ? TextDirection.ltr : TextDirection.rtl,
          child: LanguageRefresher(lang: lang, child: child ?? const SizedBox()),
        ),
      ),
    );
  }
}

// کاتێک زمان دەگۆڕێت، ئەو پەڕانەی پێشتر کراونەتەوە خۆیان نوێ نابنەوە (Navigator هەمان پەڕە دەهێڵێتەوە)
// و تەنها ئاراستەکە دەگۆڕێت. لێرەدا هەموو پەڕە کراوەکان نوێ دەکرێنەوە، بێ ئەوەی شوێن یان نووسراوەکان ون ببن.
class LanguageRefresher extends StatefulWidget {
  final String lang;
  final Widget child;
  const LanguageRefresher({super.key, required this.lang, required this.child});

  @override
  State<LanguageRefresher> createState() => _LanguageRefresherState();
}

class _LanguageRefresherState extends State<LanguageRefresher> {
  @override
  void didUpdateWidget(LanguageRefresher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lang == widget.lang) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      void refresh(Element e) {
        e.markNeedsBuild();
        e.visitChildren(refresh);
      }

      (context as Element).visitChildren(refresh);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          const Positioned.fill(child: RegistrationBackground()),
          Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // لۆگۆ پر بە بازنەکە بە بێ بینینی لێوارە سپییەکان و بە گەورەکردنەوەی بە Transform.scale
              Image.asset(
                'assets/images/logo_clear.png',
                width: 180,
                height: 180,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stack) =>
                    const Icon(Icons.local_hospital, size: 70, color: Color(0xFF2C7A7B)),
              ),
              const SizedBox(height: 40),
              
              // دوگمەی خۆتۆمارکردنی نەخۆش
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PatientRegisterScreen(
                          currentLanguage: AppLocalization.currentLang,
                        ),
                      ),
                    ).then((_) {
                      setState(() {});
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2C7A7B),
                    elevation: 4,
                    shadowColor: const Color(0x552C7A7B),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.person_add_alt_1, color: Colors.white, size: 26),
                      const SizedBox(width: 10),
                      Text(
                        AppLocalization.get('patient_reg'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 15),

              // دوگمەی خۆتۆمارکردنی ستافی تەندروستی (بچووک؛ نەخۆش دوگمە سەرەکییەکەیە)
              SizedBox(
                height: 36,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => StaffRegisterScreen(
                          selectedLanguage: AppLocalization.currentLang,
                        ),
                      ),
                    ).then((_) {
                      setState(() {});
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0x992C7A7B)),
                    backgroundColor: Colors.white.withValues(alpha: 0.7),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.medical_services_outlined, color: Color(0xFF2C7A7B), size: 16),
                      const SizedBox(width: 6),
                      Text(
                        AppLocalization.get('staff_reg'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2C7A7B),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 30),

              // دوگمەی چوونەژوورەوە
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const LoginScreen(),
                    ),
                  ).then((_) {
                    setState(() {});
                  });
                },
                child: Text(
                  AppLocalization.get('login_text'),
                  style: const TextStyle(color: Colors.black, fontSize: 13),
                ),
              ),
              const SizedBox(height: 20),

              // بەشی گۆڕینی زمانەکان بۆ هەرسێ زمان
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.language, color: Color(0xFF2C7A7B), size: 22),
                  const SizedBox(width: 8),
                  DropdownButton<String>(
                    value: AppLocalization.currentLang,
                    underline: const SizedBox(),
                    icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF2C7A7B)),
                    items: const [
                      DropdownMenuItem(value: 'ku', child: Text('کوردی (Kurdish)')),
                      DropdownMenuItem(value: 'ar', child: Text('العربية (Arabic)')),
                      DropdownMenuItem(value: 'en', child: Text('English')),
                    ],
                    onChanged: (String? newLang) {
                      if (newLang != null) {
                        setState(() {
                          AppLocalization.currentLang = newLang;
                        });
                      }
                    },
                  ),
                ],
              ),
              ),
            ],
          ),
        ),
      ),
        ],
      ),
    );
  }
}