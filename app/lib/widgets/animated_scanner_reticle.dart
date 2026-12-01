import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Bingkai bidik untuk pemindaian daun.
///
/// Sengaja tanpa gradasi atau glow kuat: di bawah sinar matahari, cahaya
/// tambahan justru mengaburkan tepi daun.
class AnimatedScannerReticle extends StatefulWidget {
  const AnimatedScannerReticle({
    super.key,
    this.size = 260,
    this.isScanning = true,
  });

  final double size;
  final bool isScanning;

  @override
  State<AnimatedScannerReticle> createState() => _AnimatedScannerReticleState();
}

class _AnimatedScannerReticleState extends State<AnimatedScannerReticle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  late final Animation<double> _scan = Tween<double>(begin: 0.06, end: 0.94)
      .animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _scan,
        builder: (context, _) {
          return Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.22),
                      width: 1,
                    ),
                  ),
                ),
              ),
              ..._brackets(),
              if (widget.isScanning)
                Positioned(
                  top: widget.size * _scan.value,
                  left: 14,
                  right: 14,
                  child: Container(
                    height: 1.6,
                    decoration: BoxDecoration(
                      color: AppTheme.lime,
                      borderRadius: BorderRadius.circular(2),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.lime.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              Center(
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _brackets() {
    const double length = 30;
    const double thickness = 3;
    const Color color = AppTheme.lime;

    return [
      _corner(top: 0, left: 0, length: length, thickness: thickness, color: color, topSide: true, leftSide: true),
      _corner(top: 0, right: 0, length: length, thickness: thickness, color: color, topSide: true, leftSide: false),
      _corner(bottom: 0, left: 0, length: length, thickness: thickness, color: color, topSide: false, leftSide: true),
      _corner(bottom: 0, right: 0, length: length, thickness: thickness, color: color, topSide: false, leftSide: false),
    ];
  }

  Widget _corner({
    double? top,
    double? bottom,
    double? left,
    double? right,
    required double length,
    required double thickness,
    required Color color,
    required bool topSide,
    required bool leftSide,
  }) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: SizedBox(
        width: length,
        height: length,
        child: Stack(
          children: [
            Positioned(
              top: topSide ? 0 : null,
              bottom: topSide ? null : 0,
              left: 0,
              right: 0,
              child: Container(
                height: thickness,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(thickness),
                ),
              ),
            ),
            Positioned(
              top: 0,
              bottom: 0,
              left: leftSide ? 0 : null,
              right: leftSide ? null : 0,
              child: Container(
                width: thickness,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(thickness),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
