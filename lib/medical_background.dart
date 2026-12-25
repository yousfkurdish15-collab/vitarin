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
