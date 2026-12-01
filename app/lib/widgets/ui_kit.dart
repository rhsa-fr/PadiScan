import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/recommendation.dart';
import '../theme/app_theme.dart';

Color severityColor(int score) {
  switch (score) {
    case 0:
      return AppTheme.primaryContainer;
    case 1:
      return const Color(0xFF7A6110);
    case 2:
      return const Color(0xFF96550F);
    case 3:
      return const Color(0xFFB04A1E);
    default:
      return AppTheme.clay;
  }
}

Color riskColor(RiskLevel risk) => switch (risk) {
      RiskLevel.rendah => AppTheme.primaryContainer,
      RiskLevel.sedang => AppTheme.ochre,
      RiskLevel.tinggi => AppTheme.clay,
    };

class Hairline extends StatelessWidget {
  const Hairline({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: const Divider(height: 1, thickness: 1),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.title,
    this.meta,
    this.trailing,
  });

  final String title;
  final String? meta;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTheme.h2),
              if (meta != null) ...[
                const SizedBox(height: 3),
                Text(meta!, style: AppTheme.caption),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    required this.foreground,
    required this.background,
    this.icon,
    this.dense = false,
  });

  final String label;
  final Color foreground;
  final Color background;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 10,
        vertical: dense ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: foreground.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 12 : 13, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: dense ? 10 : 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.1,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

class FieldCard extends StatelessWidget {
  const FieldCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppTheme.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.line),
      ),
      child: child,
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.icon,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: AppTheme.secondary),
            const SizedBox(width: 8),
          ],
          Expanded(child: Text(label, style: AppTheme.caption)),
          const SizedBox(width: 12),
          Text(
            value,
            textAlign: TextAlign.right,
            style: AppTheme.bodyStrong.copyWith(
              color: valueColor ?? AppTheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

enum NoteTone { info, success, warning, danger }

class NoteStrip extends StatelessWidget {
  const NoteStrip({
    super.key,
    required this.text,
    this.tone = NoteTone.info,
    this.icon,
  });

  final String text;
  final NoteTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (tone) {
      NoteTone.info => (AppTheme.water, AppTheme.waterSoft),
      NoteTone.success => (AppTheme.primary, AppTheme.primaryFixed),
      NoteTone.warning => (AppTheme.ochre, AppTheme.ochreSoft),
      NoteTone.danger => (AppTheme.clay, AppTheme.claySoft),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? Icons.info_outline_rounded, size: 18, color: fg),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 11.5,
                height: 1.45,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SeverityMeter extends StatelessWidget {
  const SeverityMeter({
    super.key,
    required this.score,
    this.showScale = false,
    this.height = 9,
    this.animate = true,
  });

  final int score;
  final bool showScale;
  final double height;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final color = severityColor(score);
    final bars = Row(
      children: List.generate(5, (index) {
        final active = index <= score;
        return Expanded(
          child: Container(
            height: height,
            margin: EdgeInsets.only(right: index < 4 ? 4 : 0),
            decoration: BoxDecoration(
              color: active ? color : AppTheme.line,
              borderRadius: BorderRadius.circular(height / 2),
            ),
          ),
        );
      }),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (animate)
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: score.toDouble()),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return Row(
                children: List.generate(5, (index) {
                  final active = index <= value.round();
                  return Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: height,
                      margin: EdgeInsets.only(right: index < 4 ? 4 : 0),
                      decoration: BoxDecoration(
                        color: active ? color : AppTheme.line,
                        borderRadius: BorderRadius.circular(height / 2),
                      ),
                    ),
                  );
                }),
              );
            },
          )
        else
          bars,
        if (showScale) ...[
          const SizedBox(height: 8),
          const Row(
            children: [
              Expanded(
                child: Text('0 Sehat', style: AppTheme.label),
              ),
              Expanded(
                child: Text(
                  '4 Sangat berat',
                  textAlign: TextAlign.right,
                  style: AppTheme.label,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class StatBlock extends StatelessWidget {
  const StatBlock({
    super.key,
    required this.value,
    required this.label,
    this.color,
  });

  final String value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: AppTheme.numeric.copyWith(fontSize: 26, color: color),
        ),
        const SizedBox(height: 2),
        Text(label, style: AppTheme.caption),
      ],
    );
  }
}

class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.height = 14,
    this.width,
    this.radius = 6,
  });

  final double height;
  final double? width;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Container(
          height: widget.height,
          width: widget.width,
          decoration: BoxDecoration(
            color: AppTheme.surfaceContainerHigh
                .withValues(alpha: 0.55 + 0.35 * _controller.value),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// Garis kontur sawah bertingkat. Dipakai sebagai latar tipis, bukan hiasan
/// yang menutupi konten.
class ContourPattern extends StatelessWidget {
  const ContourPattern({
    super.key,
    this.color = AppTheme.primary,
    this.opacity = 0.10,
    this.strokeWidth = 1.1,
  });

  final Color color;
  final double opacity;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _ContourPainter(
          color: color.withValues(alpha: opacity),
          strokeWidth: strokeWidth,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _ContourPainter extends CustomPainter {
  _ContourPainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    for (var line = 0; line < 7; line++) {
      final baseY = size.height * (0.18 + line * 0.11);
      final path = Path();
      final phase = line * 0.9;
      path.moveTo(-20, baseY);
      for (double x = 0; x <= size.width + 24; x += 18) {
        final y = baseY +
            math.sin((x / size.width) * math.pi * 2.2 + phase) * 7 +
            math.sin((x / size.width) * math.pi * 5.1 + phase) * 2.5;
        path.lineTo(x, y);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ContourPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.eco_outlined,
    this.action,
  });

  final String title;
  final String message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 36),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppTheme.primaryFixed,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(icon, size: 30, color: AppTheme.primary),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTheme.h2,
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTheme.body.copyWith(fontSize: 12.5),
          ),
          if (action != null) ...[
            const SizedBox(height: 20),
            action!,
          ],
        ],
      ),
    );
  }
}
