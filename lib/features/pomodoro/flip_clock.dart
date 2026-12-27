import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/grove_theme.dart';

/// Mechanical 3D split-flap flip-clock card matching the portrait & full-screen
/// landscape timer reference. When idle it renders a single crisp face with a
/// hinge seam; whenever [value] changes (every second, minute, or hour) the top
/// flap folds down over the center hinge to reveal the new digit, followed by
/// the new bottom flap snapping into place with realistic depth & shadow.
class FlipClockCard extends StatefulWidget {
  const FlipClockCard({
    super.key,
    required this.value,
    this.width,
    this.height,
    this.cardColor = GroveTheme.pomoCardDark,
    this.digitColor = GroveTheme.pomoDigit,
    this.seamColor = GroveTheme.pomoBlack,
    this.borderColor = GroveTheme.pomoBorder,
    this.animate = true,
  });

  final String value;
  final double? width;
  final double? height;
  final Color cardColor;
  final Color digitColor;
  final Color seamColor;
  final Color borderColor;
  final bool animate;

  @override
  State<FlipClockCard> createState() => _FlipClockCardState();
}

class _FlipClockCardState extends State<FlipClockCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late String _prevValue;
  late String _currentValue;

  static const Duration _flipDuration = Duration(milliseconds: 460);

  @override
  void initState() {
    super.initState();
    _prevValue = widget.value;
    _currentValue = widget.value;
    _anim = AnimationController(
      vsync: this,
      duration: _flipDuration,
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant FlipClockCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _prevValue = _currentValue;
      _currentValue = widget.value;
      if (widget.animate) {
        _anim.forward(from: 0.0);
      } else {
        _anim.value = 1.0;
      }
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Widget _buildFullFace({
    required String text,
    required double width,
    required double height,
    required double fontSize,
    required bool isTopHalf,
    double shadeAlpha = 0.0,
  }) {
    final radius = math.min(30.0, math.min(width, height) * 0.16);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: widget.cardColor,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: widget.borderColor.withValues(alpha: 0.72),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(math.max(0, radius - 1)),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Subtle top-half specular sheen for physical split-flap realism.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: height / 2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.055),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  text,
                  style: TextStyle(
                    color: widget.digitColor,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -2,
                    height: 1.0,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            if (shadeAlpha > 0)
              Positioned(
                top: isTopHalf ? 0 : height / 2,
                left: 0,
                right: 0,
                height: height / 2,
                child: ColoredBox(
                  color: Colors.black.withValues(
                    alpha: shadeAlpha.clamp(0.0, 0.55),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildClippedHalf({
    required String text,
    required double width,
    required double height,
    required double fontSize,
    required bool isTop,
    double shadeAlpha = 0.0,
  }) {
    return ClipRect(
      child: Align(
        alignment: isTop ? Alignment.topCenter : Alignment.bottomCenter,
        heightFactor: 0.5,
        child: _buildFullFace(
          text: text,
          width: width,
          height: height,
          fontSize: fontSize,
          isTopHalf: isTop,
          shadeAlpha: shadeAlpha,
        ),
      ),
    );
  }

  Widget _seamOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Center(
          child: Container(
            height: 3.5,
            decoration: BoxDecoration(
              color: widget.seamColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 3,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: LayoutBuilder(
        builder: (ctx, box) {
          final w = box.maxWidth.isFinite ? box.maxWidth : (widget.width ?? 160);
          final h =
              box.maxHeight.isFinite ? box.maxHeight : (widget.height ?? 180);
          final fontSize = math.min(w * 0.56, h * 0.78);
          final radius = math.min(30.0, math.min(w, h) * 0.16);

          return AnimatedBuilder(
            animation: _anim,
            builder: (context, _) {
              final t = widget.animate ? _anim.value : 1.0;
              final isFlipping = widget.animate && t < 1.0 && _prevValue != _currentValue;

              return DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.36),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: !isFlipping
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          _buildFullFace(
                            text: _currentValue,
                            width: w,
                            height: h,
                            fontSize: fontSize,
                            isTopHalf: true,
                          ),
                          _seamOverlay(),
                        ],
                      )
                    : _buildFlippingStack(t, w, h, fontSize),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildFlippingStack(double t, double w, double h, double fontSize) {
    // Phase 1 (0.0 -> 0.5): Old top flap folds forward/down to 90 deg.
    // Phase 2 (0.5 -> 1.0): New bottom flap drops from 90 deg down to 0 deg.
    final inFirstHalf = t <= 0.5;
    final phase = inFirstHalf
        ? Curves.easeIn.transform((t * 2.0).clamp(0.0, 1.0))
        : Curves.easeOut.transform(((t - 0.5) * 2.0).clamp(0.0, 1.0));

    // Subtle shadow cast onto the resting lower half while the top flap falls.
    final bottomUnderShadow = inFirstHalf ? phase * 0.24 : (1.0 - phase) * 0.30;

    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
        // 1. Static upper half showing the incoming value (revealed as old flap falls).
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _buildClippedHalf(
            text: _currentValue,
            width: w,
            height: h,
            fontSize: fontSize,
            isTop: true,
            shadeAlpha: inFirstHalf ? (1.0 - phase) * 0.16 : 0.0,
          ),
        ),
        // 2. Static lower half showing the outgoing value (covered by new bottom flap).
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: _buildClippedHalf(
            text: _prevValue,
            width: w,
            height: h,
            fontSize: fontSize,
            isTop: false,
            shadeAlpha: bottomUnderShadow,
          ),
        ),
        // 3. Animated flap hinged cleanly at the exact center seam line.
        if (inFirstHalf)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Transform(
              key: const ValueKey('flip_top_flap'),
              alignment: Alignment.bottomCenter,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0015)
                ..rotateX(phase * (math.pi / 2)),
              child: _buildClippedHalf(
                text: _prevValue,
                width: w,
                height: h,
                fontSize: fontSize,
                isTop: true,
                shadeAlpha: phase * 0.44,
              ),
            ),
          )
        else
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Transform(
              key: const ValueKey('flip_bottom_flap'),
              alignment: Alignment.topCenter,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0015)
                ..rotateX(-(1.0 - phase) * (math.pi / 2)),
              child: _buildClippedHalf(
                text: _currentValue,
                width: w,
                height: h,
                fontSize: fontSize,
                isTop: false,
                shadeAlpha: (1.0 - phase) * 0.44,
              ),
            ),
          ),
        // 4. Crisp horizontal hinge seam across the center split.
        _seamOverlay(),
        ],
      ),
    );
  }
}
