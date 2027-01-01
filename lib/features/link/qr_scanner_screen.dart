import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../core/state/app_state.dart';
import '../../core/theme/grove_theme.dart';
import '../../core/widgets/motion_helpers.dart';
import 'link_service.dart';

/// Returns true on platforms where `mobile_scanner` supports a live camera.
bool get isLiveQrScannerSupported {
  if (kIsWeb) return true;
  return Platform.isAndroid || Platform.isIOS || Platform.isMacOS;
}

/// Sleek, QuellGram-themed live barcode/QR scanner screen.
/// Returns the raw scanned pairing string via `Navigator.pop(context, rawValue)`,
/// or `null` if cancelled or the user chooses to paste a link manually.
class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  /// Returns `paste` when the user asks to switch to manual link paste,
  /// otherwise returns the scanned QR string (or `null` when dismissed).
  static Future<String?> open(BuildContext context) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const QrScannerScreen(),
      ),
    );
  }

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen>
    with SingleTickerProviderStateMixin {
  MobileScannerController? _controller;
  late final AnimationController _scanAnim;
  bool _handled = false;
  bool _invalidFlash = false;

  @override
  void initState() {
    super.initState();
    _scanAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    if (isLiveQrScannerSupported) {
      _controller = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
        formats: const [BarcodeFormat.qrCode],
      );
    }
  }

  @override
  void dispose() {
    _scanAnim.dispose();
    _controller?.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw == null || raw.isEmpty) continue;
      final parsed = LinkService.parsePairingInput(raw);
      if (parsed != null) {
        _handled = true;
        Navigator.of(context).pop(raw);
        return;
      }
      if (!_invalidFlash && mounted) {
        setState(() => _invalidFlash = true);
        Future<void>.delayed(const Duration(seconds: 2), () {
          if (mounted) setState(() => _invalidFlash = false);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final animate = effectiveAnimationsEnabled(context, state);
    if (!animate && _scanAnim.isAnimating) {
      _scanAnim.stop();
    } else if (animate && !_scanAnim.isAnimating) {
      _scanAnim.repeat(reverse: true);
    }

    if (!isLiveQrScannerSupported || _controller == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF060A07),
        appBar: AppBar(
          title: const Text('Scan barcode'),
          backgroundColor: const Color(0xFF060A07),
          foregroundColor: GroveTheme.brandBeige,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.qr_code_scanner_rounded,
                    size: 64,
                    color: GroveTheme.brandBeige,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Camera scanning is available on Android, iOS, and macOS.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: const Color(0xFFF2F0EA),
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'On Windows, paste the pairing link from your other QuellGram device to sync directly over local Wi-Fi.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFFA3B3A6),
                        ),
                  ),
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: GroveTheme.brandBeige,
                      foregroundColor: const Color(0xFF09110C),
                    ),
                    onPressed: () => Navigator.of(context).pop('__paste__'),
                    icon: const Icon(Icons.link_rounded),
                    label: const Text('Paste Wi-Fi link'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller!,
            onDetect: _onDetect,
            errorBuilder: (ctx, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_off_rounded,
                      size: 56,
                      color: GroveTheme.brandBeige,
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Camera unavailable',
                      style: TextStyle(
                        color: Color(0xFFF2F0EA),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Allow camera access in Settings or paste the local Wi-Fi pairing link instead.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFFA3B3A6)),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: GroveTheme.brandBeige,
                        foregroundColor: const Color(0xFF09110C),
                      ),
                      onPressed: () => Navigator.of(context).pop('__paste__'),
                      icon: const Icon(Icons.link_rounded),
                      label: const Text('Paste Wi-Fi link'),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Translucent framing overlay with QuellGram corner reticle
          IgnorePointer(
            child: CustomPaint(
              painter: _ScannerOverlayPainter(
                scanT: animate ? _scanAnim.value : 0.5,
                accent: _invalidFlash
                    ? const Color(0xFFE05E63)
                    : const Color(0xFF4FC07B),
              ),
            ),
          ),

          // Animated scan beam driven smoothly
          if (animate)
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _scanAnim,
                builder: (_, __) => CustomPaint(
                  painter: _ScannerBeamPainter(
                    scanT: _scanAnim.value,
                    accent: _invalidFlash
                        ? const Color(0xFFE05E63)
                        : const Color(0xFF4FC07B),
                  ),
                ),
              ),
            ),

          // Top bar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    IconButton.filledTonal(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: const Color(0xFFF2F0EA),
                      ),
                      tooltip: 'Close scanner',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Scan QuellGram Barcode',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFFF2F0EA),
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: GroveTheme.brandBeige,
                      ),
                      tooltip: 'Toggle flash',
                      icon: const Icon(Icons.flash_on_rounded),
                      onPressed: () => _controller?.toggleTorch(),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filledTonal(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: GroveTheme.brandBeige,
                      ),
                      tooltip: 'Switch camera',
                      icon: const Icon(Icons.cameraswitch_rounded),
                      onPressed: () => _controller?.switchCamera(),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Bottom hint + Paste fallback
          Positioned(
            left: 20,
            right: 20,
            bottom: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: _invalidFlash
                              ? const Color(0xFFE05E63)
                              : Colors.white24,
                        ),
                      ),
                      child: Text(
                        _invalidFlash
                            ? 'Not a QuellGram pairing barcode'
                            : 'Point camera at a QuellGram QR code',
                        style: const TextStyle(
                          color: Color(0xFFF2F0EA),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1F3D2B),
                        foregroundColor: GroveTheme.brandBeige,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop('__paste__'),
                      icon: const Icon(Icons.link_rounded, size: 18),
                      label: const Text('Paste Wi-Fi link instead'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScannerOverlayPainter extends CustomPainter {
  _ScannerOverlayPainter({required this.scanT, required this.accent});
  final double scanT;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final boxSide = (size.shortestSide * 0.68).clamp(200.0, 290.0);
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2 - 18),
      width: boxSide,
      height: boxSide,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(24));

    final bg = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(rrect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(bg, Paint()..color = Colors.black.withValues(alpha: 0.56));

    // Crisp corner brackets
    final p = Paint()
      ..color = accent
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const len = 30.0;
    const rad = 22.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(rect.left, rect.top + len)
        ..lineTo(rect.left, rect.top + rad)
        ..quadraticBezierTo(rect.left, rect.top, rect.left + rad, rect.top)
        ..lineTo(rect.left + len, rect.top),
      p,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(rect.right - len, rect.top)
        ..lineTo(rect.right - rad, rect.top)
        ..quadraticBezierTo(rect.right, rect.top, rect.right, rect.top + rad)
        ..lineTo(rect.right, rect.top + len),
      p,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(rect.left, rect.bottom - len)
        ..lineTo(rect.left, rect.bottom - rad)
        ..quadraticBezierTo(rect.left, rect.bottom, rect.left + rad, rect.bottom)
        ..lineTo(rect.left + len, rect.bottom),
      p,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(rect.right - len, rect.bottom)
        ..lineTo(rect.right - rad, rect.bottom)
        ..quadraticBezierTo(
          rect.right,
          rect.bottom,
          rect.right,
          rect.bottom - rad,
        )
        ..lineTo(rect.right, rect.bottom - len),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant _ScannerOverlayPainter old) =>
      old.accent != accent;
}

class _ScannerBeamPainter extends CustomPainter {
  _ScannerBeamPainter({required this.scanT, required this.accent});
  final double scanT;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final boxSide = (size.shortestSide * 0.68).clamp(200.0, 290.0);
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2 - 18),
      width: boxSide,
      height: boxSide,
    );
    final y = rect.top + 20 + (rect.height - 40) * scanT;
    final beamRect = Rect.fromLTWH(rect.left + 16, y - 1.5, rect.width - 32, 3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(beamRect, const Radius.circular(99)),
      Paint()
        ..shader = LinearGradient(
          colors: [
            accent.withValues(alpha: 0.0),
            accent.withValues(alpha: 0.92),
            accent.withValues(alpha: 0.0),
          ],
        ).createShader(beamRect),
    );
  }

  @override
  bool shouldRepaint(covariant _ScannerBeamPainter old) =>
      old.scanT != scanT || old.accent != accent;
}
