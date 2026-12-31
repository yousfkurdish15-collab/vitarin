import 'dart:ui' show PointerDeviceKind;
// ui_theme.dart
// سیستەمی دیزاینی ڤیتارین (وەک ئەپی ڤێرتێکس: پاک، ڕووناک، کارتی سپی بە هێڵی تەنک).
// هەموو ڕەنگەکان لێرەن، بۆ ئەوەی پەڕەکان لەگەڵ یەک بگونجێن. ڕەنگی سەرەکی: سەوزی ڤیتارین.

import 'package:flutter/material.dart';

class VC {
  // ڕەنگی سەرەکی (لۆگۆی ڤیتارین)
  static const teal = Color(0xFF0F8A8E);
  static const navy = Color(0xFF17507A); // ئایکۆنی تێری شینی تۆخ (وەک دیزاینەکە)
  static const tealDark = Color(0xFF1F5F60);
  static const tealSoft = Color(0xFFE6F2F2);
  // دۆخەکان (نەرم و لەگەڵ یەک گونجاو)
  static const green = Color(0xFF1FA45B); // تەواو / سەرکەوتوو
  static const greenDark = Color(0xFF1F6B43);
  static const greenSoft = Color(0xFFE7F5EC);
  static const red = Color(0xFFE53935); // مەترسی / سڕینەوە
  static const redDark = Color(0xFF9E2F25);
  static const redSoft = Color(0xFFFCEBE8);
  static const orange = Color(0xFFF57C00); // چاوەڕوان / ئاگاداری
  static const orangeDark = Color(0xFF9A5B05);
  static const orangeSoft = Color(0xFFFDF2E1);
  static const blue = Color(0xFF1E6FD9); // زانیاری
  static const blueSoft = Color(0xFFE8F1FC);
  static const purple = Color(0xFF7B4FD6); // تاقیگە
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
        color: b == null ? Colors.white : Color.alphaBlend(_tileColor(b.icon).withValues(alpha: 0.12), Colors.white),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x1A10242B), blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: Center(child: b == null ? w : IconTheme(data: IconThemeData(color: _tileColor(b.icon), size: 24), child: b.icon)),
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
    return Theme(
      data: Theme.of(context).copyWith(iconButtonTheme: const IconButtonThemeData()),
      child: ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false, dragDevices: PointerDeviceKind.values.toSet()),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [if (lead != null) Padding(padding: const EdgeInsets.only(top: 8, left: 6, right: 6), child: lead!), for (final c in children) _tile(c)]),
      ),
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

// ===== سەردێڕی نوێ: باکگراوندی ڕووناک + شەپۆلی سەوز لە گۆشەی سەرەوە + دوگمەی بازنەیی سپی =====
class VAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? title;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final Widget? leading;
  final bool? centerTitle;
  final double? titleSpacing;
  final double? toolbarHeight;
  final bool automaticallyImplyLeading;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double? elevation;
  final IconThemeData? iconTheme;
  final bool wave;
  final bool gradient;
  const VAppBar({
    this.wave = true,
    this.gradient = false,
    super.key,
    this.title,
    this.actions,
    this.bottom,
    this.leading,
    this.centerTitle,
    this.titleSpacing,
    this.toolbarHeight,
    this.automaticallyImplyLeading = true,
    this.backgroundColor,
    this.foregroundColor,
    this.elevation,
    this.iconTheme,
  });

  @override
  Size get preferredSize => Size.fromHeight((toolbarHeight ?? 64) + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Theme(
      data: t.copyWith(
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: VC.teal,
            shape: const CircleBorder(),
            elevation: 2,
            shadowColor: const Color(0x3310242B),
            fixedSize: const Size(42, 42),
          ),
        ),
      ),
      child: AppBar(
        title: title,
        actions: actions == null ? null : [...actions!, const SizedBox(width: 8)],
        bottom: bottom,
        leading: leading,
        centerTitle: centerTitle ?? true,
        titleSpacing: titleSpacing,
        toolbarHeight: toolbarHeight ?? 64,
        automaticallyImplyLeading: automaticallyImplyLeading,
        backgroundColor: backgroundColor ?? Colors.transparent,
        elevation: elevation,
        iconTheme: iconTheme ?? const IconThemeData(color: VC.teal),
        actionsIconTheme: const IconThemeData(color: VC.teal),
        foregroundColor: gradient ? Colors.white : foregroundColor,
        flexibleSpace: gradient
            ? const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0B7FA0), Color(0xFF14A3A0)])), child: SizedBox.expand())
            : (wave ? const WaveHeader() : null),
      ),
    );
  }
}

// پاشبنەمای سەردێڕ: ڕووناک لەگەڵ دوو شەپۆلی سەوزی تێکەڵاو لە گۆشەی سەرەوە
class WaveHeader extends StatelessWidget {
  const WaveHeader({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _WavePainter(MediaQuery.paddingOf(context).top + 76), child: const SizedBox.expand());
}

class _WavePainter extends CustomPainter {
  final double maxH;
  _WavePainter(this.maxH);
  @override
  void paint(Canvas canvas, Size size) {
    // شەپۆلەکە تەنها لە بەشی ناونیشاندایە (نەک لە ژێر تاب و دوگمەکان)
    final w = size.width, h = size.height < maxH ? size.height : maxH;
    canvas.drawRect(Offset.zero & size, Paint()..color = VC.bg);
    final big = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.42, 0)
      ..cubicTo(w * 0.30, h * 0.18, w * 0.18, h * 0.30, w * 0.06, h * 0.62)
      ..quadraticBezierTo(w * 0.03, h * 0.72, 0, h * 0.78)
      ..close();
    canvas.drawPath(
      big,
      Paint()
        ..shader = const LinearGradient(colors: [Color(0xFF0B7FA0), Color(0xFF16B3A5)], begin: Alignment.topLeft, end: Alignment.bottomRight)
            .createShader(Rect.fromLTWH(0, 0, w * 0.45, h)),
    );
    final soft = Path()
      ..moveTo(w * 0.42, 0)
      ..lineTo(w * 0.56, 0)
      ..cubicTo(w * 0.40, h * 0.22, w * 0.22, h * 0.45, w * 0.10, h * 0.80)
      ..quadraticBezierTo(w * 0.05, h * 0.95, 0, h)
      ..lineTo(0, h * 0.78)
      ..quadraticBezierTo(w * 0.03, h * 0.72, w * 0.06, h * 0.62)
      ..cubicTo(w * 0.18, h * 0.30, w * 0.30, h * 0.18, w * 0.42, 0)
      ..close();
    canvas.drawPath(soft, Paint()..color = const Color(0x6640C9C0));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ئایکۆنی ڕەنگی تێر (گرادیەنت، وەک دیزاینەکە). size ≤ 34: بێ پاشبنەما (بۆ خانەی نووسین)
Widget sIcon(IconData icon, Color color, double size) => ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(color, Colors.white, 0.18)!, Color.lerp(color, Colors.black, 0.22)!],
      ).createShader(r),
      child: Icon(icon, size: size, color: color),
    );

Widget vIcon(IconData icon, Color color, {double size = 40}) => size <= 34
    ? Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: sIcon(icon, color, 26))
    : Container(
        width: size,
        height: size,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(color: Color.alphaBlend(color.withValues(alpha: 0.12), Colors.white), borderRadius: BorderRadius.circular(size * 0.32)),
        child: Center(child: sIcon(icon, color, size * 0.58)),
      );


// ڕەنگی ئایکۆنی کارتە بچووکەکان: هەر بەشێک ڕەنگی خۆی
Color _tileColor(Widget icon) {
  final d = icon is Icon ? icon.icon : null;
  final m = {
    Icons.emergency: VC.red,
    Icons.shield: VC.purple,
    Icons.account_balance_wallet: VC.green,
    Icons.account_balance: VC.green,
    Icons.wifi_tethering: VC.blue,
    Icons.person_add_alt_1: VC.blue,
    Icons.history_edu: VC.orange,
    Icons.bar_chart: VC.purple,
    Icons.settings: VC.slate,
    Icons.logout: VC.red,
    Icons.account_circle: VC.blue,
    Icons.event_available: VC.orange,
    Icons.badge: VC.teal,
  };
  return (d != null ? m[d] : null) ?? VC.teal;
}

// دوگمەی سەرەکی: سەوزی تێکەڵاو، خڕ، ناو لە ناوەڕاست و بازنەی سپی بە تیر لە کۆتایی (وەک دیزاینەکە)
class VPrimaryButton extends StatelessWidget {
  final Widget label;
  final VoidCallback? onPressed;
  final double height;
  const VPrimaryButton({super.key, required this.label, required this.onPressed, this.height = 58});
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onPressed == null ? 0.6 : 1,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(height / 2),
            gradient: const LinearGradient(colors: [Color(0xFF0E7C86), Color(0xFF17A59B)]),
            boxShadow: const [BoxShadow(color: Color(0x550E7C86), blurRadius: 16, offset: Offset(0, 7))],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(height / 2),
              onTap: onPressed,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  DefaultTextStyle.merge(style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800), child: label),
                  PositionedDirectional(
                    end: 8,
                    child: Container(
                      width: height - 16,
                      height: height - 16,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: const Icon(Icons.arrow_back, color: Color(0xFF0E7C86)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

// وێنەی دڵ: دڵێکی سەوزی تێکەڵاو + هێڵی لێدانی دڵ + ستێتۆسکۆپ (بۆ بانەری سەرەوە)
class HeartArt extends StatelessWidget {
  final double size;
  const HeartArt({super.key, this.size = 130});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size * 1.25,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: CustomPaint(painter: _HeartPainter())),
            PositionedDirectional(
              start: -size * 0.12,
              bottom: -size * 0.12,
              width: size * 0.62,
              child: Image.asset('assets/images/stethoscope.png', errorBuilder: (_, __, ___) => const SizedBox()),
            ),
          ],
        ),
      );
}

class _HeartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.height * 1.05, h = s.height;
    final ox = (s.width - w) / 2;
    Path heart(double inset) {
      final x0 = ox + inset, y0 = inset, ww = w - inset * 2, hh = h - inset * 2;
      return Path()
        ..moveTo(x0 + ww / 2, y0 + hh * 0.98)
        ..cubicTo(x0 - ww * 0.05, y0 + hh * 0.62, x0 + ww * 0.02, y0 + hh * 0.02, x0 + ww * 0.28, y0 + hh * 0.04)
        ..cubicTo(x0 + ww * 0.40, y0 + hh * 0.05, x0 + ww * 0.48, y0 + hh * 0.14, x0 + ww / 2, y0 + hh * 0.22)
        ..cubicTo(x0 + ww * 0.52, y0 + hh * 0.14, x0 + ww * 0.60, y0 + hh * 0.05, x0 + ww * 0.72, y0 + hh * 0.04)
        ..cubicTo(x0 + ww * 0.98, y0 + hh * 0.02, x0 + ww * 1.05, y0 + hh * 0.62, x0 + ww / 2, y0 + hh * 0.98)
        ..close();
    }

    canvas.drawShadow(heart(0), const Color(0xFF0B5F6E), 10, false);
    canvas.drawPath(
      heart(0),
      Paint()
        ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3FD0C0), Color(0xFF0E8C95), Color(0xFF0B5F7A)])
            .createShader(Rect.fromLTWH(ox, 0, w, h)),
    );
    // لمعە
    canvas.drawPath(
      heart(h * 0.08),
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.center, colors: [Colors.white.withValues(alpha: 0.45), Colors.white.withValues(alpha: 0)])
            .createShader(Rect.fromLTWH(ox, 0, w, h * 0.6)),
    );
    // هێڵی لێدانی دڵ
    final y = h * 0.48;
    final ecg = Path()
      ..moveTo(ox - w * 0.12, y)
      ..lineTo(ox + w * 0.30, y)
      ..lineTo(ox + w * 0.38, y - h * 0.10)
      ..lineTo(ox + w * 0.46, y + h * 0.18)
      ..lineTo(ox + w * 0.56, y - h * 0.30)
      ..lineTo(ox + w * 0.64, y + h * 0.06)
      ..lineTo(ox + w * 0.70, y)
      ..lineTo(ox + w * 1.12, y);
    canvas.drawPath(
      ecg,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * 0.05
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// کارتی بچووکی سپی بە ئایکۆنی ڕەنگ تێر و ناو (ڕیزی بەشەکان لە دیزاینەکەدا)
class VTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const VTile({super.key, required this.icon, required this.color, required this.label, required this.onTap, this.selected = false});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 100,
          decoration: BoxDecoration(
            color: selected ? Color.alphaBlend(color.withValues(alpha: 0.10), Colors.white) : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: selected ? color : Colors.white, width: 1.8),
            boxShadow: const [BoxShadow(color: Color(0x1A17507A), blurRadius: 14, offset: Offset(0, 6))],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              sIcon(icon, color, 40),
              const SizedBox(height: 8),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: VC.ink)),
            ],
          ),
        ),
      );
}
