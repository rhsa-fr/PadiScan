import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/recommendation.dart';
import '../theme/app_theme.dart';

/// Tangga keparahan 0-4 sebagai interpolasi dua token, tanpa heksa baru.
///
/// Tingkat 0 memakai hijau pinus; tingkat 1-4 bergerak dari ochre ke clay di
/// sepanjang garis yang sama sehingga kenaikan tingkat terbaca sebagai warna,
/// bukan hanya sebagai label.
Color severityColor(int score) {
  if (score <= 0) return AppTheme.primaryContainer;
  final t = ((score - 1) / 3).clamp(0.0, 1.0);
  return Color.lerp(AppTheme.ochre, AppTheme.clay, t)!;
}

Color riskColor(RiskLevel risk) => switch (risk) {
      RiskLevel.rendah => AppTheme.primaryContainer,
      RiskLevel.sedang => AppTheme.ochre,
      RiskLevel.tinggi => AppTheme.clay,
    };

/// Kotak ikon 44x44 bersudut 16 dengan isian tipis dari warna aksennya.
///
/// Menjadi satu-satunya cara ikon pendamping judul digambar, supaya berat
/// visual antar baris tetap sama.
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    this.color,
    this.background,
    this.size = 44,
    this.iconSize = 22,
    this.radius = 16,
  });

  final IconData icon;
  final Color? color;
  final Color? background;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final foreground = color ?? AppTheme.primary;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? foreground.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(icon, size: iconSize, color: foreground),
    );
  }
}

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
                const SizedBox(height: 4),
                Text(
                  meta!,
                  style: AppTheme.caption
                      .copyWith(color: AppTheme.onSurfaceVariant),
                ),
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
      height: dense ? 22 : 24,
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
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
              fontSize: dense ? 10.5 : 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0,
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
    this.padding = const EdgeInsets.all(18),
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
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: const [AppTheme.shadowCard],
      ),
      child: child,
    );
  }
}

/// Baris menu: satu ikon berwarna, judul, keterangan, dan chevron.
///
/// Dipakai untuk daftar yang bisa ditekan. Tingginya tidak pernah di bawah 68
/// supaya tetap nyaman disentuh di lapangan.
class MenuTile extends StatelessWidget {
  const MenuTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.accent,
    this.trailing,
    this.showChevron = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color? accent;
  final Widget? trailing;
  final bool showChevron;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: padding,
      child: Row(
        children: [
          IconBadge(icon: icon, color: accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStrong,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.caption
                        .copyWith(color: AppTheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ] else if (showChevron) ...[
            const SizedBox(width: 8),
            Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(
                color: AppTheme.surfaceContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppTheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        boxShadow: const [AppTheme.shadowCard],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: content,
          ),
        ),
      ),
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
            Icon(icon, size: 16, color: AppTheme.onSurfaceVariant),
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
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: fg.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon ?? Icons.info_rounded, size: 18, color: fg),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12.5,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Batang kontinu untuk porsi luas daun yang terklasifikasi lesi.
///
/// Keparahan pada data evaluasi tidak pernah melewati 1, sehingga skala lima
/// tingkat mengiklankan tingkat yang tidak pernah terjadi. Nilai yang dibaca
/// pengguna karena itu adalah hasil pengukuran lesi, bukan perkiraan model.
class SeverityMeter extends StatelessWidget {
  const SeverityMeter({
    super.key,
    required this.lesionRatio,
    this.score = 0,
    this.height = 10,
    this.animate = true,
    this.showLabel = true,
  });

  final double lesionRatio;
  final int score;
  final double height;
  final bool animate;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final color = severityColor(score);
    final value =
        lesionRatio.isFinite ? lesionRatio.clamp(0.0, 1.0).toDouble() : 0.0;

    Widget bar(double factor) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: LinearProgressIndicator(
          value: factor,
          minHeight: height,
          backgroundColor: AppTheme.surfaceContainerHigh,
          color: color,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (animate)
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: value),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, animated, _) => bar(animated),
          )
        else
          bar(value),
        if (showLabel) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'Luas lesi',
                style: AppTheme.caption
                    .copyWith(color: AppTheme.onSurfaceVariant),
              ),
              const Spacer(),
              Text(
                '${(value * 100).toStringAsFixed(2)}% daun',
                style: AppTheme.caption.copyWith(
                  color: AppTheme.onSurface,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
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
        const SizedBox(height: 4),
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
    this.icon = Icons.eco_rounded,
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
      padding: const EdgeInsets.fromLTRB(24, 34, 24, 32),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: const [AppTheme.shadowCard],
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppTheme.primaryFixed,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 26, color: AppTheme.primary),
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
            style: AppTheme.body.copyWith(color: AppTheme.onSurfaceVariant),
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
