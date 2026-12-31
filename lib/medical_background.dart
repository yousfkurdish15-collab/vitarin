import 'dart:math' as math;

import 'package:flutter/material.dart';

// باکگراوندی جوڵاوی 3D: ئایکۆنی تەندروستی کە بە قووڵی جیاواز بەرز دەبنەوە و دەسووڕێنەوە.
// light = true بۆ پەڕەی سپی (ئایکۆنی سەوزی کاڵ)، false بۆ پەڕەی تاریک (ئایکۆنی سپی).
class MedicalBackground extends StatefulWidget {
  final bool light;
  final int count;
  const MedicalBackground({super.key, this.light = true, this.count = 22});

  @override
  State<MedicalBackground> createState() => _MedicalBackgroundState();
}

class _Particle {
  final IconData icon;
  final double x; // شوێنی ئاسۆیی 0..1
  final double z; // قووڵی 0..1 (نزیک = گەورەتر و ڕوونتر)
  final double phase; // دەستپێکی 0..1
  final double speed; // خێرایی بەرزبوونەوە
  final double spin; // خێرایی سووڕانەوە
  final double sway; // لەرینەوەی ئاسۆیی
  const _Particle(
    this.icon,
    this.x,
    this.z,
    this.phase,
    this.speed,
    this.spin,
    this.sway,
  );
}

const List<IconData> _medicalIcons = [
  Icons.favorite,
  Icons.medical_services,
  Icons.local_hospital,
  Icons.healing,
  Icons.vaccines,
  Icons.medication,
  Icons.monitor_heart,
  Icons.bloodtype,
  Icons.health_and_safety,
  Icons.biotech,
  Icons.medication_liquid,
  Icons.elderly,
  Icons.thermostat,
  Icons.add_circle,
];

class _MedicalBackgroundState extends State<MedicalBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 30),
  )..repeat();
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    final r = math.Random(7);
    _particles =
        List.generate(widget.count, (i) {
          return _Particle(
            _medicalIcons[i % _medicalIcons.length],
            r.nextDouble(),
            0.25 + r.nextDouble() * 0.75,
            r.nextDouble(),
            1 + r.nextInt(3).toDouble(),
            (r.nextBool() ? 1 : -1) * (1 + r.nextInt(2)).toDouble(),
            0.02 + r.nextDouble() * 0.04,
          );
        })..sort(
          (a, b) => a.z.compareTo(b.z),
        ); // دوورەکان سەرەتا، نزیکەکان لە سەرەوە
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.light ? const Color(0xFF2C7A7B) : Colors.white;
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight;
          return AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              return Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  for (final p in _particles) _buildParticle(p, t, w, h, base),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildParticle(_Particle p, double t, double w, double h, Color base) {
    final size = 16 + 38 * p.z;
    // لە خوارەوە بۆ سەرەوە دەڕوات و دووبارە دەستپێدەکاتەوە (speed ژمارەی تەواوە، بۆیە دووبارەبوونەوەکە بێ پچڕانە)
    final progress = (p.phase + t * p.speed) % 1.0;
    final y = h + size - progress * (h + size * 2);
    final angle = 2 * math.pi * (t * p.spin + p.phase);
    final x = (p.x + math.sin(angle) * p.sway) * w - size / 2;
    final opacity = (widget.light ? 0.06 + 0.16 * p.z : 0.10 + 0.28 * p.z);
    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0015) // پێرسپێکتیڤ بۆ هەستی 3D
      ..rotateX(math.cos(angle) * 0.6)
      ..rotateY(math.sin(angle) * 1.0)
      ..rotateZ(math.sin(angle * 2) * 0.3);
    return Positioned(
      left: x,
      top: y,
      child: Transform(
        alignment: Alignment.center,
        transform: matrix,
        child: Icon(
          p.icon,
          size: size,
          color: base.withValues(alpha: opacity),
        ),
      ),
    );
  }
}

// باکگراوندی پەڕەی خۆتۆمارکردن: سپیی شینباو، شەشپاڵوی کاڵ لە سەرەوە،
// ستێتۆسکۆپ لە خوارەوەی چەپ و شەپۆلی سەوز لە خوارەوەی ڕاست. هەمووی بە نەرمی دەجوڵێن.
class RegistrationBackground extends StatefulWidget {
  const RegistrationBackground({super.key});

  @override
  State<RegistrationBackground> createState() => _RegistrationBackgroundState();
}

class _RegistrationBackgroundState extends State<RegistrationBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          return AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              final a = _c.value * 2 * math.pi;
              return Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _RegistrationPainter(_c.value)),
                  ),
                  // ستێتۆسکۆپ بە لەرینەوەیەکی کەم
                  Positioned(
                    left: -w * 0.05,
                    bottom: 4 + math.sin(a) * 4,
                    width: math.min(w * 0.52, 270),
                    child: child!,
                  ),
                ],
              );
            },
            child: Opacity(
              opacity: 0.95,
              child: Image.asset(
                'assets/images/stethoscope.png',
                fit: BoxFit.contain,
                errorBuilder: (context, error, stack) => const SizedBox(),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RegistrationPainter extends CustomPainter {
  final double t;
  _RegistrationPainter(this.t);

  static const _teal = Color(0xFF0F6B70);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final a = t * 2 * math.pi;

    // ١. باکگراوندی سپیی شینباو
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF7FAFC), Color(0xFFEFF5F8), Color(0xFFE4EEF3)],
        ).createShader(Offset.zero & size),
    );

    // ٢. تۆڕی شەشپاڵوی کاڵ لە سەرەوە (بە هێواشی دەخزێت و ڕووناک دەبێتەوە)
    const r = 34.0;
    final hw = math.sqrt(3) * r;
    final drift = t * hw; // لە هەر خولێکدا یەک خانە دەخزێت، بۆیە بێ پچڕانە
    final hexH = h * 0.34;
    for (var row = 0; row * r * 1.5 < hexH + r; row++) {
      final cy = row * r * 1.5;
      final fade = (1 - cy / hexH).clamp(0.0, 1.0);
      if (fade <= 0) continue;
      final offset = (row.isOdd ? hw / 2 : 0) + drift;
      for (var col = -2; col * hw < w + hw * 2; col++) {
        final cx = col * hw + offset;
        final shimmer = 0.5 + 0.5 * math.sin(a + col * 0.7 + row * 1.1);
        final path = Path();
        for (var k = 0; k < 6; k++) {
          final ang = math.pi / 6 + k * math.pi / 3;
          final p = Offset(cx + r * math.cos(ang), cy + r * math.sin(ang));
          k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        path.close();
        canvas.drawPath(
          path,
          Paint()
            ..color = const Color(0xFFB8CBD6)
                .withValues(alpha: (0.25 + 0.25 * shimmer) * fade)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
      }
    }

    // ٢-ب. شەپۆلی سەوز لە گۆشەی سەرەوەی چەپ + پەڵەی شینی کاڵ لە لای ڕاست (وەک دیزاینە نوێیەکە)
    final top = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.46, 0)
      ..cubicTo(w * 0.34, h * 0.05 + math.sin(a) * 4, w * 0.16, h * 0.10, 0, h * 0.20)
      ..close();
    canvas.drawPath(
      top,
      Paint()
        ..shader = const LinearGradient(colors: [Color(0xFF1F7F7A), Color(0xFF6CCFC0)], begin: Alignment.topLeft, end: Alignment.bottomRight)
            .createShader(Rect.fromLTWH(0, 0, w * 0.5, h * 0.2)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.46, 0)
        ..lineTo(w * 0.62, 0)
        ..cubicTo(w * 0.45, h * 0.07, w * 0.2, h * 0.14, 0, h * 0.27)
        ..lineTo(0, h * 0.20)
        ..cubicTo(w * 0.16, h * 0.10, w * 0.34, h * 0.05, w * 0.46, 0)
        ..close(),
      Paint()..color = const Color(0x3355C2B0),
    );
    for (final b in [
      [1.05, 0.34, 0.42],
      [1.0, 0.62, 0.30],
      [-0.05, 0.70, 0.26],
    ]) {
      canvas.drawCircle(
        Offset(w * b[0], h * b[1] + math.sin(a + b[1] * 5) * 6),
        w * b[2],
        Paint()
          ..shader = RadialGradient(colors: [const Color(0xFFBFE6F0).withValues(alpha: 0.55), const Color(0xFFBFE6F0).withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: Offset(w * b[0], h * b[1]), radius: w * b[2])),
      );
    }

    // ٢-ج. گەڵای سەوزی بچووک کە بە هێواشی دەلەرنەوە
    for (final l in [
      [0.12, 0.17, 22.0, -0.6],
      [0.05, 0.22, 10.0, -0.3],
      [0.88, 0.32, 18.0, 0.5],
      [0.10, 0.47, 24.0, -0.8],
      [0.91, 0.45, 18.0, 0.7],
      [0.08, 0.77, 14.0, -0.5],
      [0.90, 0.80, 20.0, 0.6],
    ]) {
      final c = Offset(w * l[0], h * l[1] + math.sin(a + l[0] * 9) * 5);
      final sz = l[2];
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(l[3] + math.sin(a + l[1] * 7) * 0.12);
      final leaf = Path()
        ..moveTo(-sz, 0)
        ..quadraticBezierTo(0, -sz * 0.85, sz, 0)
        ..quadraticBezierTo(0, sz * 0.85, -sz, 0)
        ..close();
      canvas.drawPath(
        leaf,
        Paint()
          ..shader = const LinearGradient(colors: [Color(0xFF8BD36A), Color(0xFF2E9E5B)]).createShader(Rect.fromCircle(center: Offset.zero, radius: sz)),
      );
      canvas.drawLine(Offset(-sz * 0.8, 0), Offset(sz * 0.8, 0), Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 1);
      canvas.restore();
    }

    // ٣. شەپۆلی سەوز لە خوارەوەی ڕاست
    for (var i = 0; i < 3; i++) {
      final shift = math.sin(a + i * 0.8) * 10;
      final wave = Path()
        ..moveTo(w * (0.18 + i * 0.16) + shift, h)
        ..quadraticBezierTo(
          w * 0.62,
          h * (0.93 - i * 0.025) - shift,
          w,
          h * (0.79 + i * 0.05) + shift,
        )
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(
        wave,
        Paint()
          ..shader = LinearGradient(
            colors: [
              _teal.withValues(alpha: 0.35 + i * 0.25),
              const Color(0xFF2A9FA1).withValues(alpha: 0.35 + i * 0.2),
            ],
          ).createShader(Rect.fromLTWH(0, h * 0.75, w, h * 0.25)),
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.05 + math.sin(a) * 8, h)
        ..quadraticBezierTo(w * 0.6, h * 0.90, w, h * 0.74 + math.sin(a) * 8),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_RegistrationPainter old) => old.t != t;
}
