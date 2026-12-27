import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Consistent Phoenix mascot stages & poses — ALL derived strictly from the
/// user's attached `phoenix_transparent.png` artwork.
enum PhoenixPose {
  ashes,
  egg,
  chick,
  full,
  sleeping,
  flying,
  outlineFill,
  watermark,
}

/// Maps a monthly completion ratio (0.0 .. 1.0) to its Phoenix growth stage.
PhoenixPose phoenixStageForCompletion(double ratio) {
  final r = ratio.clamp(0.0, 1.0);
  if (r < 0.25) return PhoenixPose.ashes;
  if (r < 0.50) return PhoenixPose.egg;
  if (r < 0.80) return PhoenixPose.chick;
  return PhoenixPose.full;
}

/// Authentic feather plume cropped directly from the user's Phoenix artwork.
class PhoenixFeather extends StatelessWidget {
  const PhoenixFeather({
    super.key,
    this.size = 20,
    this.color = const Color(0xFFEADFC8),
    this.isFlame = false,
    this.opacity = 1.0,
  });

  final double size;
  final Color color;
  final bool isFlame;
  final double opacity;

  static const String assetPath = 'assets/images/phoenix_feather.png';

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(
      assetPath,
      width: size,
      height: size * 0.68,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );

    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: isFlame
          ? img
          : ColorFiltered(
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
              child: img,
            ),
    );
  }
}

/// Multi-layer articulated Phoenix composed from the separated wings, tail,
/// and body PNGs derived from the user's exact `phoenix_transparent.png`.
/// Allows natural flapping wings and undulating tail motion.
class ArticulatedPhoenix extends StatelessWidget {
  const ArticulatedPhoenix({
    super.key,
    required this.size,
    this.flapAngle = 0.0,
    this.tailWave = 0.0,
    this.tintColor,
    this.blendMode = BlendMode.srcIn,
  });

  final double size;

  /// Flap phase in radians (0 = resting natural position).
  final double flapAngle;

  /// Tail wave phase in radians.
  final double tailWave;

  /// Optional solid tint (used for outline/silhouette/watermark/grey modes).
  final Color? tintColor;
  final BlendMode blendMode;

  static const double aspect = 1024 / 677;

  Widget _layer(String path, double w, double h) {
    final img = Image.asset(
      path,
      width: w,
      height: h,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
    );
    if (tintColor == null) return img;
    return ColorFiltered(
      colorFilter: ColorFilter.mode(tintColor!, blendMode),
      child: img,
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = size * aspect;
    final h = size;
    final leftAngle = math.sin(flapAngle) * 0.24;
    final rightAngle = -math.sin(flapAngle + 0.18) * 0.22;
    final tailAngle = math.sin(tailWave) * 0.12;

    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Flowing multi-plume tail layer
          Transform(
            alignment: const Alignment(-1.0 + 2 * 0.529, -1.0 + 2 * 0.613),
            transform: Matrix4.rotationZ(tailAngle),
            child: _layer('assets/images/phoenix_tail.png', w, h),
          ),
          // Right (far) wing layer
          Transform(
            alignment: const Alignment(-1.0 + 2 * 0.711, -1.0 + 2 * 0.482),
            transform: Matrix4.rotationZ(rightAngle)
              ..multiply(Matrix4.diagonal3Values(1.0, 1.0 - math.sin(flapAngle).abs() * 0.14, 1.0)),
            child: _layer('assets/images/phoenix_wing_right.png', w, h),
          ),
          // Left (near) sweeping wing layer
          Transform(
            alignment: const Alignment(-1.0 + 2 * 0.590, -1.0 + 2 * 0.465),
            transform: Matrix4.rotationZ(leftAngle)
              ..multiply(Matrix4.diagonal3Values(1.0, 1.0 - math.sin(flapAngle).abs() * 0.10, 1.0)),
            child: _layer('assets/images/phoenix_wing_left.png', w, h),
          ),
          // Core body, head, crest, beak, talons (anchors joints seamlessly!)
          _layer('assets/images/phoenix_body.png', w, h),
        ],
      ),
    );
  }
}

/// Unified Phoenix mascot widget used in every section of Quiet Gram.
/// Strictly uses the user's attached `phoenix_transparent.png` artwork.
class PhoenixMascot extends StatefulWidget {
  const PhoenixMascot({
    super.key,
    required this.pose,
    this.size = 64,
    this.color = const Color(0xFFEADFC8),
    this.accentColor = const Color(0xFFD98A4E),
    this.fillProgress = 1.0,
    this.eyesOpen = false,
    this.spreadWings = false,
    this.animate = true,
  });

  final PhoenixPose pose;
  final double size;
  final Color color;
  final Color accentColor;
  final double fillProgress;
  final bool eyesOpen;
  final bool spreadWings;
  final bool animate;

  static const String fullAsset = 'assets/images/phoenix_full.png';
  static const double aspect = 1024 / 677;
  // Exact eye center measured from phoenix_full.png (760.8, 154.0) / (1024, 677).
  static const double eyeNormX = 0.7430;
  static const double eyeNormY = 0.2275;

  @override
  State<PhoenixMascot> createState() => _PhoenixMascotState();
}

class _PhoenixMascotState extends State<PhoenixMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop;

  @override
  void initState() {
    super.initState();
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    if (widget.animate) _loop.repeat(reverse: false);
  }

  @override
  void didUpdateWidget(covariant PhoenixMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_loop.isAnimating) {
      _loop.repeat(reverse: false);
    } else if (!widget.animate && _loop.isAnimating) {
      _loop.stop();
      _loop.value = 0.0;
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  Widget _baseImage(double height, {Color? tint, double opacity = 1.0}) {
    Widget img = Image.asset(
      PhoenixMascot.fullAsset,
      width: height * PhoenixMascot.aspect,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
    );
    if (tint != null) {
      img = ColorFiltered(
        colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
        child: img,
      );
    }
    if (opacity < 1.0) {
      img = Opacity(opacity: opacity.clamp(0.0, 1.0), child: img);
    }
    return img;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _loop,
      builder: (context, _) {
        final t = widget.animate ? _loop.value * math.pi * 2 : 0.0;
        final h = widget.size;
        final w = h * PhoenixMascot.aspect;

        switch (widget.pose) {
          case PhoenixPose.full:
            return Transform.translate(
              offset: Offset(0, math.sin(t) * (h * 0.025)),
              child: widget.animate
                  ? ArticulatedPhoenix(
                      size: h * 0.88,
                      flapAngle: t,
                      tailWave: t - 0.7,
                    )
                  : _baseImage(h * 0.88),
            );

          case PhoenixPose.flying:
            return Transform.translate(
              offset: Offset(0, math.sin(t * 2) * (h * 0.04)),
              child: ArticulatedPhoenix(
                size: h,
                flapAngle: t * 2,
                tailWave: t * 2 - 0.8,
              ),
            );

          case PhoenixPose.watermark:
            return _baseImage(h * 0.86, tint: widget.color, opacity: 0.12);

          case PhoenixPose.outlineFill:
            final fill = widget.fillProgress.clamp(0.0, 1.0);
            final scale = widget.spreadWings ? 1.18 : 1.0;
            return AnimatedScale(
              scale: scale,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutBack,
              child: SizedBox(
                width: w,
                height: h,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Faint base silhouette derived directly from phoenix_full.png
                    _baseImage(h, tint: widget.color, opacity: 0.25),
                    // Vertical progress-clipped solid fill derived from phoenix_full.png
                    if (fill > 0.01)
                      ClipRect(
                        clipper: _BottomFillClipper(fraction: fill),
                        child: _baseImage(
                          h,
                          tint: widget.color,
                          opacity: widget.spreadWings ? 1.0 : 0.88,
                        ),
                      ),
                  ],
                ),
              ),
            );

          case PhoenixPose.ashes:
            // Stage 1: Exact Phoenix silhouette resting low in ash & drifting embers.
            return SizedBox(
              width: w,
              height: h,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  _baseImage(h * 0.88, tint: const Color(0xFF7D7872), opacity: 0.38),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _EmberSpecksPainter(phase: t, count: 6),
                    ),
                  ),
                ],
              ),
            );

          case PhoenixPose.egg:
            // Stage 2: Exact Phoenix silhouette softly glowing inside warm amber shell aura.
            return SizedBox(
              width: w,
              height: h,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: h * 0.72,
                    height: h * 0.88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFFF5B72E).withValues(alpha: 0.32),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                  _baseImage(h * 0.78, tint: widget.accentColor, opacity: 0.65),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _EmberSpecksPainter(phase: t, count: 4),
                    ),
                  ),
                ],
              ),
            );

          case PhoenixPose.chick:
            // Stage 3: Rising smaller vibrant real Phoenix with warm ember halo.
            return Transform.translate(
              offset: Offset(0, math.sin(t) * (h * 0.03)),
              child: Opacity(
                opacity: 0.90,
                child: widget.animate
                    ? ArticulatedPhoenix(
                        size: h * 0.74,
                        flapAngle: t,
                        tailWave: t - 0.5,
                      )
                    : _baseImage(h * 0.74),
              ),
            );

          case PhoenixPose.sleeping:
            // Resting exact Phoenix with closed-eyelid arc over its real eye coordinate.
            // Opens its eyes with golden glow when PIN is correct!
            final drawH = h;
            final drawW = h * PhoenixMascot.aspect;
            final eyeX = drawW * PhoenixMascot.eyeNormX;
            final eyeY = drawH * PhoenixMascot.eyeNormY;
            return Transform.translate(
              offset: Offset(0, math.sin(t) * (h * 0.018)),
              child: SizedBox(
                width: drawW,
                height: drawH,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Opacity(
                      opacity: widget.eyesOpen ? 1.0 : 0.72,
                      child: _baseImage(drawH),
                    ),
                    // Exact eye eyelid / glowing awake sparkle overlay
                    Positioned(
                      left: eyeX - drawH * 0.075,
                      top: eyeY - drawH * 0.075,
                      child: SizedBox(
                        width: drawH * 0.15,
                        height: drawH * 0.15,
                        child: CustomPaint(
                          painter: _PhoenixEyeOverlayPainter(
                            eyesOpen: widget.eyesOpen,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
        }
      },
    );
  }
}

class _BottomFillClipper extends CustomClipper<Rect> {
  _BottomFillClipper({required this.fraction});
  final double fraction;

  @override
  Rect getClip(Size size) {
    final top = size.height * (1.0 - fraction);
    return Rect.fromLTRB(0, top, size.width, size.height);
  }

  @override
  bool shouldReclip(covariant _BottomFillClipper oldClipper) =>
      oldClipper.fraction != fraction;
}

class _EmberSpecksPainter extends CustomPainter {
  _EmberSpecksPainter({required this.phase, required this.count});
  final double phase;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < count; i++) {
      final frac = (i + 1) / (count + 1);
      final x = size.width * (0.18 + frac * 0.64) + math.sin(phase + i * 1.4) * 4;
      final y = size.height * (0.72 - ((phase / (math.pi * 2) + i * 0.31) % 1.0) * 0.55);
      canvas.drawCircle(
        Offset(x, y),
        (size.height * 0.036).clamp(1.2, 3.2),
        Paint()..color = const Color(0xFFF5B72E).withValues(alpha: 0.72),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EmberSpecksPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

class _PhoenixEyeOverlayPainter extends CustomPainter {
  _PhoenixEyeOverlayPainter({required this.eyesOpen});
  final bool eyesOpen;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    if (eyesOpen) {
      // Soft golden awake glint
      canvas.drawCircle(
        c,
        size.width * 0.34,
        Paint()
          ..color = const Color(0xFFFFD166).withValues(alpha: 0.52)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(
        Offset(c.dx - size.width * 0.08, c.dy - size.height * 0.08),
        size.width * 0.12,
        Paint()..color = Colors.white,
      );
    } else {
      // Cream eyelid patch covering dark eye + peaceful closed curve
      canvas.drawOval(
        Rect.fromCenter(
          center: c,
          width: size.width * 0.68,
          height: size.height * 0.44,
        ),
        Paint()..color = const Color(0xFFF6ECD5),
      );
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(c.dx, c.dy - size.height * 0.04),
          width: size.width * 0.56,
          height: size.height * 0.32,
        ),
        0.15,
        math.pi - 0.30,
        false,
        Paint()
          ..color = const Color(0xFF423A36)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (size.width * 0.12).clamp(1.0, 2.2)
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PhoenixEyeOverlayPainter oldDelegate) =>
      oldDelegate.eyesOpen != eyesOpen;
}
