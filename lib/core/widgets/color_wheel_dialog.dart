import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/color_utils.dart';

/// Opens a polished interactive HSV colour wheel dialog with live readability
/// contrast preview. Works smoothly on touch and desktop mouse/trackpad.
Future<Color?> showColorWheelDialog(
  BuildContext context, {
  required Color initialColor,
  String title = 'Pick a colour',
  List<Color> presets = const [
    Color(0xFF1F3D2B),
    Color(0xFF4F8A68),
    Color(0xFFD4B483),
    Color(0xFFEADFC8),
    Color(0xFF6B9AC4),
    Color(0xFFD97757),
    Color(0xFFC96F8B),
    Color(0xFF8C7BB8),
    Color(0xFF4CA6A8),
    Color(0xFFE5B23E),
  ],
}) {
  return showDialog<Color>(
    context: context,
    builder: (_) => _ColorWheelDialog(
      initialColor: initialColor,
      title: title,
      presets: presets,
    ),
  );
}

class _ColorWheelDialog extends StatefulWidget {
  const _ColorWheelDialog({
    required this.initialColor,
    required this.title,
    required this.presets,
  });

  final Color initialColor;
  final String title;
  final List<Color> presets;

  @override
  State<_ColorWheelDialog> createState() => _ColorWheelDialogState();
}

class _ColorWheelDialogState extends State<_ColorWheelDialog> {
  late HSVColor _hsv;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initialColor);
  }

  Color get _selected => _hsv.toColor();

  void _updateFromLocalOffset(Offset localPos, double size) {
    final center = Offset(size / 2, size / 2);
    final radius = size / 2 - 4;
    final dx = localPos.dx - center.dx;
    final dy = localPos.dy - center.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    final clampedDist = dist.clamp(0.0, radius);
    double angle = math.atan2(dy, dx) * 180 / math.pi;
    if (angle < 0) angle += 360;
    setState(() {
      _hsv = _hsv
          .withHue(angle)
          .withSaturation((clampedDist / radius).clamp(0.0, 1.0));
    });
  }

  @override
  Widget build(BuildContext context) {
    final fg = ColorUtils.readableOn(_selected);
    final ratio = ColorUtils.contrastRatio(_selected, fg);
    const wheelSize = 216.0;

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 280,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Live readability preview banner.
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: _selected,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Readable text preview',
                      style: TextStyle(
                        color: fg,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    Text(
                      '${ColorUtils.toHex(_selected)} · ${ratio.toStringAsFixed(1)}:1',
                      style: TextStyle(
                        color: fg.withValues(alpha: 0.85),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              // Interactive HSV wheel.
              GestureDetector(
                onPanDown: (d) => _updateFromLocalOffset(d.localPosition, wheelSize),
                onPanUpdate: (d) => _updateFromLocalOffset(d.localPosition, wheelSize),
                child: CustomPaint(
                  size: const Size.square(wheelSize),
                  painter: _HueWheelPainter(hsv: _hsv),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.brightness_6_outlined, size: 18),
                  Expanded(
                    child: Slider(
                      value: _hsv.value,
                      min: 0.12,
                      max: 1.0,
                      activeColor: _selected,
                      onChanged: (v) => setState(() => _hsv = _hsv.withValue(v)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: widget.presets.map((c) {
                  final isCurrent = c.toARGB32() == _selected.toARGB32();
                  return InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () => setState(() => _hsv = HSVColor.fromColor(c)),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isCurrent
                              ? Theme.of(context).colorScheme.onSurface
                              : Colors.black26,
                          width: isCurrent ? 2.5 : 1,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: _selected,
            foregroundColor: fg,
          ),
          onPressed: () => Navigator.pop(context, _selected),
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

class _HueWheelPainter extends CustomPainter {
  _HueWheelPainter({required this.hsv});
  final HSVColor hsv;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 4;

    final sweepColors = List<Color>.generate(
      13,
      (i) => HSVColor.fromAHSV(1, (i * 30.0) % 360, 1, hsv.value).toColor(),
    );

    final sweepPaint = Paint()
      ..shader = SweepGradient(colors: sweepColors).createShader(
        Rect.fromCircle(center: center, radius: radius),
      );
    canvas.drawCircle(center, radius, sweepPaint);

    final satPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          HSVColor.fromAHSV(1, 0, 0, hsv.value).toColor(),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, satPaint);

    // Subtle wheel rim.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Selector thumb.
    final angle = hsv.hue * math.pi / 180;
    final dist = hsv.saturation * radius;
    final thumb = Offset(
      center.dx + math.cos(angle) * dist,
      center.dy + math.sin(angle) * dist,
    );
    canvas.drawCircle(
      thumb,
      10,
      Paint()..color = hsv.toColor(),
    );
    canvas.drawCircle(
      thumb,
      10,
      Paint()
        ..color = ColorUtils.readableOn(hsv.toColor())
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant _HueWheelPainter oldDelegate) =>
      oldDelegate.hsv != hsv;
}
