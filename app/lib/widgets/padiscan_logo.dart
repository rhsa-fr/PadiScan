import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Logo PadiScan: satu helai daun dengan titik pengamatan.
///
/// Warna solid, bukan gradasi, agar tetap terbaca di layar kamera yang gelap
/// maupun di atas kertas terang.
class PadiScanLogo extends StatelessWidget {
  const PadiScanLogo({
    super.key,
    this.size = 36,
    this.animate = false,
  });

  final double size;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PadiScanLogoPainter()),
    );
  }
}

class _PadiScanLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final leafPaint = Paint()
      ..color = const Color(0xFF1B8A57)
      ..style = PaintingStyle.fill;

    final leafPath = Path()
      ..moveTo(w * 0.20, h * 0.85)
      ..cubicTo(w * 0.15, h * 0.45, w * 0.45, h * 0.15, w * 0.85, h * 0.12)
      ..cubicTo(w * 0.65, h * 0.45, w * 0.55, h * 0.70, w * 0.20, h * 0.85)
      ..close();
    canvas.drawPath(leafPath, leafPaint);

    final veinPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = max(1.2, w * 0.035)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final veinPath = Path()
      ..moveTo(w * 0.27, h * 0.77)
      ..quadraticBezierTo(w * 0.48, h * 0.50, w * 0.77, h * 0.21);
    canvas.drawPath(veinPath, veinPaint);

    final nodePaint = Paint()
      ..color = const Color(0xFFE3A63F)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w * 0.85, h * 0.12), w * 0.085, nodePaint);

    final ringPaint = Paint()
      ..color = const Color(0xFFE3A63F).withValues(alpha: 0.45)
      ..strokeWidth = max(1.0, w * 0.025)
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(Offset(w * 0.85, h * 0.12), w * 0.15, ringPaint);

    final reticlePaint = Paint()
      ..color = AppTheme.primaryLight.withValues(alpha: 0.65)
      ..strokeWidth = max(1.0, w * 0.03)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawArc(
      Rect.fromCircle(center: Offset(w * 0.5, h * 0.5), radius: w * 0.45),
      pi * 0.78,
      pi * 0.40,
      false,
      reticlePaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(w * 0.5, h * 0.5), radius: w * 0.45),
      pi * 1.78,
      pi * 0.36,
      false,
      reticlePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
