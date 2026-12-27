import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../state/app_state.dart';

/// Returns true only when both the app Animation switch AND system
/// reduce-motion setting allow animations.
bool effectiveAnimationsEnabled(BuildContext context, AppState state) {
  final systemReduced = MediaQuery.disableAnimationsOf(context);
  return state.animationsEnabled && !systemReduced;
}

/// Soft, slow ambient background gradient wash tied to the current theme colour.
/// Completely static when [animate] is false.
class AmbientGradientBackground extends StatefulWidget {
  const AmbientGradientBackground({
    super.key,
    required this.accentColor,
    required this.animate,
    required this.child,
  });

  final Color accentColor;
  final bool animate;
  final Widget child;

  @override
  State<AmbientGradientBackground> createState() =>
      _AmbientGradientBackgroundState();
}

class _AmbientGradientBackgroundState extends State<AmbientGradientBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    );
    if (widget.animate) _ctrl.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant AmbientGradientBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    } else if (!widget.animate && _ctrl.isAnimating) {
      _ctrl.stop();
      _ctrl.value = 0.0;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = widget.animate ? _ctrl.value : 0.0;
        final alpha = isDark ? 0.11 : 0.075;
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-0.7 + t * 1.25, -0.78 + t * 0.45),
              radius: 1.4,
              colors: [
                widget.accentColor.withValues(alpha: alpha),
                Colors.transparent,
              ],
            ),
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Morphing dock icon with a smooth flowing gradient shimmer when selected.
/// Transitions cleanly between outline and filled shapes.
class MorphDockIcon extends StatefulWidget {
  const MorphDockIcon({
    super.key,
    required this.outlineIcon,
    required this.filledIcon,
    required this.selected,
    required this.animate,
    this.accentColor,
    this.secondaryColor,
    this.color,
    this.size = 23,
  });

  final IconData outlineIcon;
  final IconData filledIcon;
  final bool selected;
  final bool animate;
  final Color? accentColor;
  final Color? secondaryColor;
  final Color? color;
  final double size;

  @override
  State<MorphDockIcon> createState() => _MorphDockIconState();
}

class _MorphDockIconState extends State<MorphDockIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer;

  @override
  void initState() {
    super.initState();
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    if (widget.selected && widget.animate) {
      _shimmer.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant MorphDockIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shouldRun = widget.selected && widget.animate;
    if (shouldRun && !_shimmer.isAnimating) {
      _shimmer.repeat();
    } else if (!shouldRun && _shimmer.isAnimating) {
      _shimmer.stop();
      _shimmer.value = 0.0;
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseAccent = widget.accentColor ?? widget.color;
    final iconWidget = Icon(
      widget.selected ? widget.filledIcon : widget.outlineIcon,
      key: ValueKey<bool>(widget.selected),
      size: widget.size,
      color: widget.selected ? Colors.white : widget.color,
    );

    final Widget themed = (widget.selected && baseAccent != null)
        ? AnimatedBuilder(
            animation: _shimmer,
            builder: (context, child) {
              final angle = widget.animate
                  ? _shimmer.value * math.pi * 2
                  : 0.4;
              final secondary = widget.secondaryColor ??
                  Color.lerp(baseAccent, const Color(0xFFF5EBD5), 0.58)!;
              return ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (bounds) => LinearGradient(
                  begin: Alignment(math.cos(angle), math.sin(angle)),
                  end: Alignment(-math.cos(angle), -math.sin(angle)),
                  colors: [baseAccent, secondary, baseAccent],
                ).createShader(bounds),
                child: child,
              );
            },
            child: iconWidget,
          )
        : Icon(
            widget.selected ? widget.filledIcon : widget.outlineIcon,
            key: ValueKey<bool>(widget.selected),
            size: widget.size,
            color: widget.color,
          );

    if (!widget.animate) return themed;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, anim) => ScaleTransition(
        scale: Tween<double>(begin: 0.72, end: 1.0).animate(anim),
        child: FadeTransition(opacity: anim, child: child),
      ),
      child: KeyedSubtree(key: ValueKey<bool>(widget.selected), child: themed),
    );
  }
}

/// Sleek bottom dock with a sliding gradient pill indicator and flowing
/// gradient-animated icons for To-Do, Tracker, Notes, Pomodoro, and Progress.
class QuietGramGradientDock extends StatefulWidget {
  const QuietGramGradientDock({
    super.key,
    required this.selectedIndex,
    required this.items,
    required this.accentColor,
    required this.secondaryColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.mutedColor,
    required this.animate,
    required this.onSelected,
  });

  final int selectedIndex;
  final List<(IconData, IconData, String, Color)> items;
  final Color accentColor;
  final Color secondaryColor;
  final Color surfaceColor;
  final Color borderColor;
  final Color mutedColor;
  final bool animate;
  final ValueChanged<int> onSelected;

  @override
  State<QuietGramGradientDock> createState() => _QuietGramGradientDockState();
}

class _QuietGramGradientDockState extends State<QuietGramGradientDock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flow;

  @override
  void initState() {
    super.initState();
    _flow = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    if (widget.animate) _flow.repeat();
  }

  @override
  void didUpdateWidget(covariant QuietGramGradientDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_flow.isAnimating) {
      _flow.repeat();
    } else if (!widget.animate && _flow.isAnimating) {
      _flow.stop();
      _flow.value = 0.0;
    }
  }

  @override
  void dispose() {
    _flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.items.length;
    return Container(
      decoration: BoxDecoration(
        color: widget.surfaceColor,
        border: Border(
          top: BorderSide(color: widget.borderColor.withValues(alpha: 0.7)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slotW = constraints.maxWidth / count;
              return Stack(
                children: [
                  // Animated subtle flowing top accent bar
                  AnimatedBuilder(
                    animation: _flow,
                    builder: (_, _) {
                      final shift = widget.animate ? _flow.value * 2 - 1 : 0.0;
                      return Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: 2,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment(-1 + shift, 0),
                              end: Alignment(1 + shift, 0),
                              colors: [
                                Colors.transparent,
                                widget.accentColor.withValues(alpha: 0.55),
                                widget.secondaryColor.withValues(alpha: 0.65),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  // Sliding animated gradient capsule behind active tab
                  AnimatedPositioned(
                    duration: widget.animate
                        ? const Duration(milliseconds: 300)
                        : Duration.zero,
                    curve: Curves.easeOutCubic,
                    left: widget.selectedIndex * slotW + 6,
                    top: 9,
                    width: (slotW - 12).clamp(36.0, 140.0),
                    height: 34,
                    child: AnimatedBuilder(
                      animation: _flow,
                      builder: (_, _) {
                        final phase = widget.animate ? _flow.value * math.pi * 2 : 0.0;
                        return DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: LinearGradient(
                              begin: Alignment(math.cos(phase), -0.4),
                              end: Alignment(-math.cos(phase), 0.4),
                              colors: [
                                widget.accentColor.withValues(alpha: 0.24),
                                widget.secondaryColor.withValues(alpha: 0.16),
                              ],
                            ),
                            border: Border.all(
                              color: widget.accentColor.withValues(alpha: 0.30),
                              width: 1,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  // Tab buttons
                  Row(
                    children: List.generate(count, (i) {
                      final (outline, filled, label, itemAccent) = widget.items[i];
                      final selected = i == widget.selectedIndex;
                      return Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => widget.onSelected(i),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                height: 30,
                                child: Center(
                                  child: MorphDockIcon(
                                    outlineIcon: outline,
                                    filledIcon: filled,
                                    selected: selected,
                                    animate: widget.animate,
                                    accentColor: itemAccent,
                                    secondaryColor: widget.secondaryColor,
                                    color: widget.mutedColor,
                                    size: 22,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              selected
                                  ? ShaderMask(
                                      blendMode: BlendMode.srcIn,
                                      shaderCallback: (bounds) => LinearGradient(
                                        colors: [
                                          itemAccent,
                                          widget.secondaryColor,
                                        ],
                                      ).createShader(bounds),
                                      child: Text(
                                        label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10.8,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    )
                                  : Text(
                                      label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w500,
                                        color: widget.mutedColor,
                                      ),
                                    ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
