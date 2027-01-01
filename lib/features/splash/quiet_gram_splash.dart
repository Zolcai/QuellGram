import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/brand/grove_logo.dart';
import '../../core/brand/phoenix_mascot.dart';

/// Skippable ~3-second Quiet Gram loading animation:
/// 1. Starts solid dark green (#1F3D2B) with soft layered clouds waiting low.
/// 2. 0.0-1.5s: Articulated Phoenix rises from bottom flapping wings & flowing
///    tail while 3 parallax cloud layers rise with it (near faster than far).
/// 3. Background smoothly transitions dark green (#1F3D2B) -> sky blue (#4A90C2).
/// 4. 1.5-2.5s: Phoenix glides out through the top; clouds drift apart left &
///    right to reveal the exact logo fading in and gently scaling up.
/// 5. Below it, "QUIET GRAM" appears letter by letter in a beige gradient with
///    a soft dark shadow for high readability on sky blue.
/// 6. Holds briefly, then fades smoothly into the app.
/// Tap anywhere to skip. With [animate] false, shows only still logo & name.
class QuietGramSplash extends StatefulWidget {
  const QuietGramSplash({
    super.key,
    required this.onFinished,
    this.animate = true,
  });

  final VoidCallback onFinished;
  final bool animate;

  @override
  State<QuietGramSplash> createState() => _QuietGramSplashState();
}

class _QuietGramSplashState extends State<QuietGramSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _done = false;
  bool _timerCancelled = false;

  static const String _brandName = 'QUELLGRAM';
  static const String _tagline = 'Productivity to the Next Level';
  static const Color _darkGreen = Color(0xFF1F3D2B);
  static const Color _skyBlue = Color(0xFF4A90C2);

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    );
    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _finish();
      }
    });
    if (widget.animate) {
      _ctrl.forward();
    } else {
      _ctrl.value = 1.0;
      Future<void>.delayed(const Duration(milliseconds: 650), () {
        if (!_timerCancelled && mounted) _finish();
      });
    }
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _timerCancelled = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _timerCancelled = true;
    _ctrl.dispose();
    super.dispose();
  }

  /// Smooth upward flight path: starts below bottom edge, arcs gently through
  /// center, glides cleanly out above the top edge by t = 0.72 (~2.16s).
  Offset _flightPoint(double u, Size size) {
    final eased = Curves.easeInOutSine.transform(u.clamp(0.0, 1.0));
    final x = size.width * 0.50 + math.sin(eased * math.pi * 1.15) * (size.width * 0.08) - size.width * 0.04;
    final y = size.height * (1.16 - 1.38 * eased);
    return Offset(x, y);
  }

  @override
  Widget build(BuildContext context) {
    // Animation OFF / reduce-motion: strictly still logo, "QUELLGRAM", and tagline.
    if (!widget.animate) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _finish,
        child: Scaffold(
          backgroundColor: _darkGreen,
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const QuietGramLogo(size: 118),
                const SizedBox(height: 20),
                _BeigeGradientShadowText(
                  text: _brandName,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.2,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  _tagline,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.9,
                    color: Color(0xFFEADFC8),
                    shadows: [
                      Shadow(
                        color: Color(0x88000000),
                        blurRadius: 10,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: Scaffold(
        backgroundColor: _darkGreen,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            final phoenixHeight = (size.shortestSide * 0.34).clamp(112.0, 210.0);
            final phoenixWidth = phoenixHeight * ArticulatedPhoenix.aspect;

            return AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                final t = _ctrl.value; // 0.0 -> 1.0 over 3.0s

                // Smooth background transition: dark green (#1F3D2B) -> calm sky blue (#4A90C2)
                final skyT = Curves.easeInOutCubic.transform((t / 0.58).clamp(0.0, 1.0));
                final bgColor = Color.lerp(_darkGreen, _skyBlue, skyT)!;
                final bgTopTint = Color.lerp(_darkGreen, const Color(0xFF3A7BB0), skyT)!;
                final bgBottomTint = Color.lerp(const Color(0xFF152A1D), const Color(0xFF6AA8D4), skyT)!;

                // Phoenix flight: 0.00 -> 0.72 (~0.0s .. 2.16s), gliding out through the top
                final flightU = (t / 0.72).clamp(0.0, 1.0);
                final phoenixPos = _flightPoint(flightU, size);
                final showPhoenix = t < 0.74;

                // Clouds rise with parallax during 0..0.52, then drift apart 0.48..0.86
                final riseT = Curves.easeOutCubic.transform((t / 0.52).clamp(0.0, 1.0));
                final partT = Curves.easeInOutCubic.transform(((t - 0.48) / 0.38).clamp(0.0, 1.0));

                // Logo reveal: 0.52 -> 0.80 (~1.56s .. 2.40s), fade in & gently scale up
                final logoT = ((t - 0.52) / 0.28).clamp(0.0, 1.0);
                final logoEase = Curves.easeOutCubic.transform(logoT);
                final logoScale = 0.84 + 0.16 * logoEase;

                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [bgTopTint, bgColor, bgBottomTint],
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // FAR parallax cloud layer (slowest, softest)
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: _ParallaxCloudLayerPainter(
                            depth: 0,
                            riseT: riseT,
                            partT: partT,
                            tint: Color.lerp(
                              const Color(0xFFCDE0D5),
                              const Color(0xFFEAF4FB),
                              skyT,
                            )!,
                          ),
                        ),
                      ),

                      // MID parallax cloud layer
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: _ParallaxCloudLayerPainter(
                            depth: 1,
                            riseT: riseT,
                            partT: partT,
                            tint: Color.lerp(
                              const Color(0xFFDFECE3),
                              const Color(0xFFF4F9FC),
                              skyT,
                            )!,
                          ),
                        ),
                      ),

                      // Soft ember trail behind Phoenix while rising
                      if (t < 0.84)
                        RepaintBoundary(
                          child: CustomPaint(
                            painter: _EmberTrailPainter(
                              flightU: flightU,
                              pathFn: (u) => _flightPoint(u, size),
                              fadeOut: ((t - 0.62) / 0.22).clamp(0.0, 1.0),
                            ),
                          ),
                        ),

                      // Centered exact logo + letter-by-letter "QUIET GRAM" in beige gradient w/ shadow
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Opacity(
                              opacity: logoEase,
                              child: Transform.scale(
                                scale: logoScale,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(28),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.26 * logoEase),
                                        blurRadius: 24,
                                        offset: const Offset(0, 10),
                                      ),
                                    ],
                                  ),
                                  child: const QuietGramLogo(size: 118),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(_brandName.length, (i) {
                                final ch = _brandName[i];
                                if (ch == ' ') return const SizedBox(width: 11);
                                // 0.54 -> 0.85 (~1.62s .. 2.55s) letter-by-letter, then ~0.45s hold
                                final start = 0.54 + i * 0.022;
                                final ct = ((t - start) / 0.11).clamp(0.0, 1.0);
                                final cc = Curves.easeOutCubic.transform(ct);
                                return Opacity(
                                  opacity: cc,
                                  child: Transform.translate(
                                    offset: Offset(0, (1.0 - cc) * 16),
                                    child: _BeigeGradientShadowText(
                                      text: ch,
                                      style: const TextStyle(
                                        fontSize: 30,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 2.0,
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: 10),
                            Builder(
                              builder: (_) {
                                final tagT = ((t - 0.72) / 0.18).clamp(0.0, 1.0);
                                final tagEase = Curves.easeOutCubic.transform(tagT);
                                return Opacity(
                                  opacity: tagEase,
                                  child: Transform.translate(
                                    offset: Offset(0, (1.0 - tagEase) * 12),
                                    child: const Text(
                                      _tagline,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.9,
                                        color: Color(0xFFF5EBD5),
                                        shadows: [
                                          Shadow(
                                            color: Color(0xA6000000),
                                            blurRadius: 12,
                                            offset: Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),

                      // Articulated Phoenix flapping & gliding from bottom through the top!
                      if (showPhoenix)
                        Positioned(
                          left: phoenixPos.dx - phoenixWidth / 2,
                          top: phoenixPos.dy - phoenixHeight / 2,
                          child: RepaintBoundary(
                            child: Transform.rotate(
                              angle: -0.18 + math.sin(flightU * math.pi) * 0.14,
                              child: ArticulatedPhoenix(
                                size: phoenixHeight,
                                flapAngle: t * math.pi * 8.5,
                                tailWave: t * math.pi * 7.0 - 0.85,
                              ),
                            ),
                          ),
                        ),

                      // NEAR parallax cloud layer (fastest, drifts dramatically apart!)
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: _ParallaxCloudLayerPainter(
                            depth: 2,
                            riseT: riseT,
                            partT: partT,
                            tint: Color.lerp(
                              const Color(0xFFEDF4EF),
                              const Color(0xFFFFFFFF),
                              skyT,
                            )!,
                          ),
                        ),
                      ),

                      // Subtle skip hint
                      Positioned(
                        bottom: 24,
                        left: 0,
                        right: 0,
                        child: Opacity(
                          opacity: 0.55 * (1.0 - logoEase * 0.35),
                          child: Text(
                            'Tap to skip',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: const Color(0xFFF5EBD5),
                              fontSize: 12,
                              letterSpacing: 0.5,
                              shadows: [
                                Shadow(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Beige gradient text (#F5EBD5 -> #CDB993) with soft dark shadow so it stays
/// effortlessly readable over both dark green and calm sky blue.
class _BeigeGradientShadowText extends StatelessWidget {
  const _BeigeGradientShadowText({
    required this.text,
    required this.style,
  });

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Soft dark drop shadow behind gradient fill
        Text(
          text,
          style: style.copyWith(
            color: Colors.black.withValues(alpha: 0.38),
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.48),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
        ),
        // Smooth beige gradient foreground
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF5EBD5), Color(0xFFCDB993)],
          ).createShader(bounds),
          child: Text(text, style: style.copyWith(color: Colors.white)),
        ),
      ],
    );
  }
}

/// 3-depth parallax cloud painter:
/// - [depth] 0 = far (slowest, softest)
/// - [depth] 1 = mid
/// - [depth] 2 = near (fastest, brightest, widest part)
/// Starts low along the bottom edge, rises with the Phoenix, then drifts apart
/// left & right to reveal the logo and title.
class _ParallaxCloudLayerPainter extends CustomPainter {
  const _ParallaxCloudLayerPainter({
    required this.depth,
    required this.riseT,
    required this.partT,
    required this.tint,
  });

  final int depth;
  final double riseT;
  final double partT;
  final Color tint;

  // Normalized puffs: (xFactor, baseYOffset, radiusFactor, side: -1 left / +1 right)
  static const List<List<(double, double, double, double)>> _layers = [
    // Far layer
    [
      (0.14, 0.90, 0.14, -1.0),
      (0.32, 0.92, 0.16, -1.0),
      (0.50, 0.94, 0.17, 1.0),
      (0.70, 0.91, 0.15, 1.0),
      (0.88, 0.89, 0.14, 1.0),
    ],
    // Mid layer
    [
      (0.08, 0.94, 0.16, -1.0),
      (0.28, 0.95, 0.19, -1.0),
      (0.46, 0.97, 0.18, -1.0),
      (0.64, 0.96, 0.20, 1.0),
      (0.84, 0.93, 0.17, 1.0),
      (0.96, 0.95, 0.14, 1.0),
    ],
    // Near foreground layer
    [
      (0.06, 0.99, 0.19, -1.0),
      (0.26, 1.01, 0.22, -1.0),
      (0.50, 1.03, 0.21, 1.0),
      (0.76, 1.00, 0.23, 1.0),
      (0.96, 0.99, 0.18, 1.0),
    ],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final speedY = depth == 0 ? 0.22 : (depth == 1 ? 0.36 : 0.54);
    final driftX = depth == 0 ? 0.28 : (depth == 1 ? 0.48 : 0.72);
    final baseAlpha = depth == 0 ? 0.40 : (depth == 1 ? 0.58 : 0.78);
    final alpha = baseAlpha * (1.0 - partT * 0.72);
    if (alpha <= 0.01) return;

    final paint = Paint()
      ..color = tint.withValues(alpha: alpha)
      ..maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        depth == 0 ? 18 : (depth == 1 ? 10 : 6),
      );

    final puffs = _layers[depth];
    final ref = size.shortestSide;
    for (final (xf, baseYf, rf, side) in puffs) {
      final cx = size.width * (xf + side * driftX * partT);
      final cy = size.height * (baseYf - riseT * speedY);
      final r = ref * rf;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, cy), width: r * 2.15, height: r * 1.18),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ParallaxCloudLayerPainter oldDelegate) =>
      oldDelegate.riseT != riseT ||
      oldDelegate.partT != partT ||
      oldDelegate.tint != tint ||
      oldDelegate.depth != depth;
}

class _EmberTrailPainter extends CustomPainter {
  const _EmberTrailPainter({
    required this.flightU,
    required this.pathFn,
    required this.fadeOut,
  });

  final double flightU;
  final Offset Function(double) pathFn;
  final double fadeOut;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(108);
    const count = 38;
    for (int i = 0; i < count; i++) {
      final u = (i / count) * flightU;
      if (u <= 0) continue;
      final pt = pathFn(u);
      final age = (flightU - u).clamp(0.0, 1.0);
      final spread = (rng.nextDouble() - 0.5) * (24 + age * 64);
      final driftY = rng.nextDouble() * 36 * age;
      final alpha = (1.0 - age * 1.2).clamp(0.0, 1.0) * (1.0 - fadeOut);
      if (alpha <= 0.02) continue;

      final color = i % 4 == 0
          ? const Color(0xFFE34234)
          : (i % 2 == 0 ? const Color(0xFFF5B841) : const Color(0xFFF5EBD5));
      final r = (1.5 + rng.nextDouble() * 3.0) * (1.0 - age * 0.45);
      canvas.drawCircle(
        Offset(pt.dx + spread, pt.dy + driftY),
        r,
        Paint()..color = color.withValues(alpha: alpha * 0.72),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EmberTrailPainter oldDelegate) =>
      oldDelegate.flightU != flightU || oldDelegate.fadeOut != fadeOut;
}
