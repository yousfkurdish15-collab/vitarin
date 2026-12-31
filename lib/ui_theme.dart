import 'dart:ui' show PointerDeviceKind;
// ui_theme.dart
// سیستەمی دیزاینی ڤیتارین (وەک ئەپی ڤێرتێکس: پاک، ڕووناک، کارتی سپی بە هێڵی تەنک).
// هەموو ڕەنگەکان لێرەن، بۆ ئەوەی پەڕەکان لەگەڵ یەک بگونجێن. ڕەنگی سەرەکی: سەوزی ڤیتارین.

import 'package:flutter/material.dart';

class VC {
  // ڕەنگی سەرەکی (لۆگۆی ڤیتارین)
  static const teal = Color(0xFF2C7A7B);
  static const tealDark = Color(0xFF1F5F60);
  static const tealSoft = Color(0xFFE6F2F2);
  // دۆخەکان (نەرم و لەگەڵ یەک گونجاو)
  static const green = Color(0xFF2F8F5B); // تەواو / سەرکەوتوو
  static const greenDark = Color(0xFF1F6B43);
  static const greenSoft = Color(0xFFE7F5EC);
  static const red = Color(0xFFC9473A); // مەترسی / سڕینەوە
  static const redDark = Color(0xFF9E2F25);
  static const redSoft = Color(0xFFFCEBE8);
  static const orange = Color(0xFFC77C12); // چاوەڕوان / ئاگاداری
  static const orangeDark = Color(0xFF9A5B05);
  static const orangeSoft = Color(0xFFFDF2E1);
  static const blue = Color(0xFF2F6FB0); // زانیاری
  static const blueSoft = Color(0xFFE8F1FC);
  static const purple = Color(0xFF6B5BB5); // تاقیگە
  static const purpleSoft = Color(0xFFEFECFA);
  static const slate = Color(0xFF5E7380);
  // نووسین و پاشبنەما
  static const ink = Color(0xFF10242B);
  static const muted = Color(0xFF6B7A86);
  static const line = Color(0xFFE2E8EB);
  static const lineDark = Color(0xFFC7D1D6);
  static const bg = Color(0xFFF4F7F9);
  static const card = Colors.white;
}

ThemeData vitarinTheme() {
  const radius = 22.0;
  final scheme = ColorScheme.fromSeed(
    seedColor: VC.teal,
    primary: VC.teal,
    onPrimary: Colors.white,
    secondary: VC.green,
    error: VC.red,
    surface: VC.card,
    onSurface: VC.ink,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: 'Manrope', fontFamilyFallback: const ['NotoSansArabic']);
  final text = base.textTheme.apply(bodyColor: VC.ink, displayColor: VC.ink);
  final inputBorder = OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Color(0xFFE6EBEF)));
  return base.copyWith(
    scaffoldBackgroundColor: VC.bg,
    textTheme: text.copyWith(
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      bodyMedium: text.bodyMedium?.copyWith(height: 1.45),
    ),
    dividerColor: VC.line,
    dividerTheme: const DividerThemeData(color: VC.line, thickness: 1, space: 20),
    // وەک ڤێرتێکس: شریتی سەرەوەی ڕووناک (نەک ڕەنگاوڕەنگ)، نووسینی تۆخ، ئایکۆن لە ناو بازنەی سپی
    appBarTheme: const AppBarTheme(
      backgroundColor: VC.bg,
      foregroundColor: VC.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: VC.ink),
      actionsIconTheme: IconThemeData(color: VC.ink),
      titleTextStyle: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['NotoSansArabic'], fontSize: 20, fontWeight: FontWeight.w800, color: VC.ink),
    ),

    cardTheme: CardThemeData(
      color: VC.card,
      elevation: 3,
      margin: const EdgeInsets.symmetric(vertical: 7),
      surfaceTintColor: Colors.transparent,
      shadowColor: const Color(0x1F10242B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      clipBehavior: Clip.antiAlias,
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: VC.teal,
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      titleTextStyle: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['NotoSansArabic'], fontSize: 15, fontWeight: FontWeight.w600, color: VC.ink),
      subtitleTextStyle: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['NotoSansArabic'], fontSize: 13, color: VC.muted, height: 1.45),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      iconColor: VC.teal,
      collapsedIconColor: VC.muted,
      shape: RoundedRectangleBorder(side: BorderSide.none),
      collapsedShape: RoundedRectangleBorder(side: BorderSide.none),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      labelStyle: const TextStyle(color: VC.muted),
      floatingLabelStyle: const TextStyle(color: VC.teal, fontWeight: FontWeight.w600),
      prefixIconColor: VC.teal,
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(borderSide: const BorderSide(color: VC.teal, width: 1.6)),
      errorBorder: inputBorder.copyWith(borderSide: const BorderSide(color: VC.red)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: VC.teal,
        foregroundColor: Colors.white,
        elevation: 3,
        shadowColor: const Color(0x552C7A7B),
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        textStyle: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['NotoSansArabic'], fontWeight: FontWeight.w700, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: VC.teal,
        minimumSize: const Size(64, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: VC.teal,
        minimumSize: const Size(64, 44),
        side: const BorderSide(color: VC.lineDark),
        textStyle: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['NotoSansArabic'], fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: VC.teal,
        textStyle: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['NotoSansArabic'], fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: VC.teal,
      foregroundColor: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: Colors.white,
      selectedColor: VC.tealSoft,
      side: const BorderSide(color: VC.line),
      labelStyle: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['NotoSansArabic'], color: VC.ink, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      checkmarkColor: VC.teal,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['NotoSansArabic'], fontSize: 18, fontWeight: FontWeight.w700, color: VC.ink),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: VC.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentTextStyle: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['NotoSansArabic'], color: Colors.white),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: Colors.white,
      unselectedLabelColor: VC.muted,
      indicator: BoxDecoration(
        gradient: const LinearGradient(colors: [VC.teal, Color(0xFF3A9A8B)]),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x332C7A7B), blurRadius: 10, offset: Offset(0, 4))],
      ),
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      splashBorderRadius: BorderRadius.circular(18),
      labelStyle: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['NotoSansArabic'], fontWeight: FontWeight.w700),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: VC.tealSoft,
      surfaceTintColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? VC.teal : VC.muted)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontFamily: 'Manrope',
            fontFamilyFallback: const ['NotoSansArabic'],
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? VC.teal : VC.muted,
          )),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: VC.teal,
      unselectedItemColor: VC.muted,
      type: BottomNavigationBarType.fixed,
      elevation: 8,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : VC.lineDark),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? VC.teal : VC.line),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? VC.teal : Colors.transparent),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: VC.teal, linearTrackColor: VC.tealSoft),
    iconTheme: const IconThemeData(color: VC.teal),
  );
}

// ===== سەردێڕی هاوبەش: ڕیزی کارتە بچووکەکان (وەک ڤێرتێکس) =====
class QuickTiles extends StatelessWidget {
  final List<Widget> children;
  const QuickTiles({super.key, required this.children, this.lead});
  final Widget? lead;

  // هەر دوگمەیەک وەک کارتێکی بچووکی سپی بە ئایکۆن و ناو (وەک ڕیزی بەشەکانی ڤێرتێکس)
  Widget _tile(Widget w) {
    String? label;
    if (w is Labeled) {
      label = w.label;
      w = w.child;
    }
    final b = w is IconButton ? w : null;
    final box = Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x1A10242B), blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: Center(child: b == null ? w : IconTheme(data: const IconThemeData(color: VC.teal, size: 24), child: b.icon)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: SizedBox(
        width: 64,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: b?.onPressed,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              box,
              const SizedBox(height: 4),
              Text(label ?? b?.tooltip ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, height: 1.2, color: VC.slate, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false, dragDevices: PointerDeviceKind.values.toSet()),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [if (lead != null) Padding(padding: const EdgeInsets.only(top: 8, left: 6, right: 6), child: lead!), for (final c in children) _tile(c)]),
      ),
    );
  }
}

// خوارەوەی سەردێڕ: ڕیزی کارتە بچووکەکان + تابەکان
class HeaderBottom extends StatelessWidget implements PreferredSizeWidget {
  final List<Widget>? icons;
  final PreferredSizeWidget tabs;
  const HeaderBottom({super.key, required this.icons, required this.tabs, this.lead});
  final Widget? lead;
  @override
  Size get preferredSize => Size.fromHeight(tabs.preferredSize.height + (icons == null ? 0 : 84));
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [if (icons != null) QuickTiles(lead: lead, children: icons!), tabs]);
}


// ناوێک بۆ دوگمەیەکی تایبەت (زەنگ، زمان، چات...) لە ڕیزی کارتەکاندا
class Labeled extends StatelessWidget {
  final String label;
  final Widget child;
  const Labeled(this.label, this.child, {super.key});
  @override
  Widget build(BuildContext context) => child;
}
