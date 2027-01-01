import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/brand/grove_logo.dart';
import '../../core/brand/phoenix_mascot.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/color_utils.dart';
import '../../core/theme/grove_theme.dart';
import '../../core/widgets/motion_helpers.dart';
import 'link_service.dart';
import 'qr_scanner_screen.dart';

enum _LinkViewStage { gate, active, synced }

/// Cross-platform "Link a Device" screen accessible from every section's
/// three-dot menu. Never generates a barcode until the user explicitly confirms.
class LinkDeviceScreen extends StatefulWidget {
  const LinkDeviceScreen({
    super.key,
    this.initialPairUri,
    this.openScannerImmediately = false,
  });

  /// Optional deep-linked pairing URI (e.g. from `quellgram://pair?...`).
  final String? initialPairUri;

  /// When true, launches the barcode/QR scanner immediately on open.
  final bool openScannerImmediately;

  static Future<void> open(
    BuildContext context, {
    String? initialPairUri,
    bool openScannerImmediately = false,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => LinkDeviceScreen(
          initialPairUri: initialPairUri,
          openScannerImmediately: openScannerImmediately,
        ),
      ),
    );
  }

  @override
  State<LinkDeviceScreen> createState() => _LinkDeviceScreenState();
}

class _LinkDeviceScreenState extends State<LinkDeviceScreen>
    with SingleTickerProviderStateMixin {
  final LinkService _service = LinkService();
  late final AnimationController _pulseCtrl;

  _LinkViewStage _stage = _LinkViewStage.gate;
  LinkSession? _session;
  Timer? _tickTimer;
  int _remainingSec = LinkService.sessionDuration.inSeconds;
  bool _useDirectWifiQr = false;
  String? _statusMessage;
  SyncResult? _syncResult;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    final incoming = widget.initialPairUri;
    if (incoming != null && incoming.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showPullDialog(initialText: incoming);
      });
    } else if (widget.openScannerImmediately) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openScanner();
      });
    }
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _pulseCtrl.dispose();
    unawaited(_service.stopSession());
    super.dispose();
  }

  Future<void> _confirmAndGenerate() async {
    if (_starting) return;
    setState(() {
      _starting = true;
      _statusMessage = null;
    });

    final state = context.read<AppState>();
    final session = await _service.startSession(
      state,
      onExpired: () {
        if (!mounted) return;
        _tickTimer?.cancel();
        setState(() {
          _session = null;
          _stage = _LinkViewStage.gate;
          _statusMessage =
              'Barcode expired after 2 minutes for security. Confirm again for a fresh one.';
        });
      },
    );

    if (!mounted) return;
    _tickTimer?.cancel();
    setState(() {
      _session = session;
      _remainingSec = LinkService.sessionDuration.inSeconds;
      _useDirectWifiQr = session.lanQrPayload != null;
      _stage = _LinkViewStage.active;
      _starting = false;
    });

    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _session == null) return;
      final left = _session!.expiresAt.difference(DateTime.now()).inSeconds;
      if (left <= 0) {
        _tickTimer?.cancel();
        unawaited(_service.stopSession());
        setState(() {
          _session = null;
          _stage = _LinkViewStage.gate;
          _statusMessage =
              'Barcode expired after 2 minutes for security. Confirm again for a fresh one.';
        });
      } else {
        setState(() => _remainingSec = left);
      }
    });
  }

  Future<void> _revokeSession() async {
    _tickTimer?.cancel();
    await _service.stopSession();
    if (!mounted) return;
    setState(() {
      _session = null;
      _stage = _LinkViewStage.gate;
      _statusMessage = 'Barcode revoked and local Wi-Fi server stopped.';
    });
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openScanner() async {
    final scanned = await QrScannerScreen.open(context);
    if (!mounted || scanned == null || scanned.isEmpty) return;

    if (scanned == '__paste__') {
      await _showPullDialog();
      return;
    }

    final parsed = LinkService.parsePairingInput(scanned);
    if (parsed == null) {
      setState(() {
        _statusMessage = 'That barcode is not a valid QuellGram pairing code.';
      });
      return;
    }

    // Direct local Wi-Fi QR -> sync immediately without extra typing!
    if (parsed.origin != null && parsed.origin!.startsWith('http://')) {
      setState(() {
        _starting = true;
        _statusMessage = null;
      });
      try {
        final state = context.read<AppState>();
        final res = await LinkService.pullFromDevice(scanned, state);
        if (!mounted) return;
        await _service.stopSession();
        _tickTimer?.cancel();
        setState(() {
          _starting = false;
          _syncResult = res;
          _session = null;
          _stage = _LinkViewStage.synced;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _starting = false;
          _statusMessage = e.toString().replaceFirst('FormatException: ', '');
        });
      }
      return;
    }

    // Web/app QR scanned -> show clean pairing dialog with scanned URL prefilled.
    await _showPullDialog(initialText: scanned);
  }

  Future<void> _showPullDialog({String initialText = ''}) async {
    final ctrl = TextEditingController(text: initialText);
    String? error;
    bool busy = false;
    final state = context.read<AppState>();

    final result = await showModalBottomSheet<SyncResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                20 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Connect to another device',
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Paste the Direct Wi-Fi Link shown on your other QuellGram device. Your local hidden notes are always preserved.',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: ctrl,
                    autofocus: true,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Local Wi-Fi pairing URL',
                      hintText: 'http://192.168.1.24:48210/#pair=1&code=...',
                      prefixIcon: Icon(Icons.wifi_rounded),
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.error,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () async {
                            setSheet(() {
                              busy = true;
                              error = null;
                            });
                            try {
                              final res = await LinkService.pullFromDevice(
                                ctrl.text,
                                state,
                              );
                              if (ctx.mounted) Navigator.pop(ctx, res);
                            } catch (e) {
                              if (ctx.mounted) {
                                setSheet(() {
                                  busy = false;
                                  error = e
                                      .toString()
                                      .replaceFirst('FormatException: ', '');
                                });
                              }
                            }
                          },
                    icon: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync_rounded),
                    label: Text(busy ? 'Syncing…' : 'Sync now'),
                  ),
                  if (isLiveQrScannerSupported) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () {
                              Navigator.pop(ctx);
                              _openScanner();
                            },
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      label: const Text('Scan barcode with camera'),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );

    ctrl.dispose();
    if (result != null && mounted) {
      await _service.stopSession();
      _tickTimer?.cancel();
      setState(() {
        _syncResult = result;
        _session = null;
        _stage = _LinkViewStage.synced;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final animate = effectiveAnimationsEnabled(context, state);
    if (!animate && _pulseCtrl.isAnimating) {
      _pulseCtrl.stop();
    } else if (animate && !_pulseCtrl.isAnimating) {
      _pulseCtrl.repeat(reverse: true);
    }

    final primaryBg = isDark ? GroveTheme.brandBeige : GroveTheme.brandGreen;
    final primaryFg = ColorUtils.readableOn(primaryBg);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Link a Device'),
        actions: [
          if (_stage == _LinkViewStage.active)
            IconButton(
              tooltip: 'Revoke barcode',
              icon: const Icon(Icons.close_rounded),
              onPressed: _revokeSession,
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: AnimatedSwitcher(
                duration: animate
                    ? const Duration(milliseconds: 340)
                    : Duration.zero,
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) {
                  if (!animate) return child;
                  return FadeTransition(
                    opacity: anim,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.96, end: 1.0).animate(anim),
                      child: child,
                    ),
                  );
                },
                child: switch (_stage) {
                  _LinkViewStage.gate => _buildGateCard(
                      theme,
                      isDark,
                      animate,
                      primaryBg,
                      primaryFg,
                    ),
                  _LinkViewStage.active => _buildActiveSessionCard(
                      theme,
                      isDark,
                      animate,
                      primaryBg,
                      primaryFg,
                    ),
                  _LinkViewStage.synced => _buildSyncedCard(
                      theme,
                      primaryBg,
                      primaryFg,
                    ),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGateCard(
    ThemeData theme,
    bool isDark,
    bool animate,
    Color primaryBg,
    Color primaryFg,
  ) {
    return Container(
      key: const ValueKey('link_gate'),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E1812) : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: GroveTheme.brandBeige.withValues(alpha: isDark ? 0.28 : 0.45),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (_, child) {
              final scale = animate ? 1.0 + (_pulseCtrl.value * 0.05) : 1.0;
              return Transform.scale(scale: scale, child: child);
            },
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: GroveTheme.brandGreen.withValues(alpha: 0.35),
                    border: Border.all(
                      color: GroveTheme.brandBeige.withValues(alpha: 0.35),
                    ),
                  ),
                ),
                const GroveLogo(size: 56),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: GroveTheme.brandGreen.withValues(alpha: 0.32),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              'LOCAL-ONLY · ZERO CLOUD',
              style: theme.textTheme.labelSmall?.copyWith(
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
                color: isDark ? GroveTheme.brandBeige : GroveTheme.brandGreen,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Do you want to generate the barcode to connect to this device?',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'No barcode exists yet. Confirming creates a temporary 256-bit key on this device that expires in 2 minutes.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFE8B94B).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFE8B94B).withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                _statusMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
          const SizedBox(height: 18),
          _bullet(theme, 'Encrypted 256-bit session key, never sent to a cloud'),
          _bullet(theme, 'Auto-expires in 2 minutes and revokes instantly'),
          _bullet(theme, 'Hidden notes never leave this device'),
          _bullet(theme, 'Works across Android, Windows, macOS, and iOS'),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('link_scan_qr_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: primaryBg,
                foregroundColor: primaryFg,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _starting ? null : _openScanner,
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: const Text(
                'Scan barcode / QR',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              key: const Key('link_confirm_generate_btn'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _starting ? null : _confirmAndGenerate,
              icon: _starting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.qr_code_2_rounded),
              label: Text(
                _starting ? 'Preparing barcode…' : 'Yes, generate barcode',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('link_connect_other_btn'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              onPressed: () => _showPullDialog(),
              icon: const Icon(Icons.link_rounded),
              label: const Text('Paste Wi-Fi link'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bullet(ThemeData theme, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 17,
            color: Color(0xFF4FC07B),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveSessionCard(
    ThemeData theme,
    bool isDark,
    bool animate,
    Color primaryBg,
    Color primaryFg,
  ) {
    final session = _session!;
    final hasLan = session.lanQrPayload != null;
    final payload = (_useDirectWifiQr && hasLan)
        ? session.lanQrPayload!
        : session.webQrPayload;
    final mm = (_remainingSec ~/ 60).toString();
    final ss = (_remainingSec % 60).toString().padLeft(2, '0');
    final progress = (_remainingSec / LinkService.sessionDuration.inSeconds)
        .clamp(0.0, 1.0);

    return Container(
      key: const ValueKey('link_active'),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E1812) : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: GroveTheme.brandBeige.withValues(alpha: isDark ? 0.34 : 0.45),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedBuilder(
                animation: _pulseCtrl,
                builder: (_, __) => Opacity(
                  opacity: animate ? 0.5 + 0.5 * _pulseCtrl.value : 1.0,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF4FC07B),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Waiting for scan · $mm:$ss',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: const Color(0xFF4FC07B),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Smooth countdown ring framing the crisp QR code
          SizedBox(
            width: 248,
            height: 248,
            child: CustomPaint(
              painter: _CountdownRingPainter(
                progress: progress,
                trackColor: theme.colorScheme.outlineVariant
                    .withValues(alpha: 0.35),
                arcColor: progress > 0.25
                    ? const Color(0xFF4FC07B)
                    : const Color(0xFFE8B94B),
              ),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F0EA),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: QrImageView(
                    data: payload,
                    version: QrVersions.auto,
                    size: 196,
                    backgroundColor: const Color(0xFFF2F0EA),
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Color(0xFF1F3D2B),
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Color(0xFF0A140E),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (hasLan) ...[
            const SizedBox(height: 14),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.wifi_rounded, size: 16),
                  label: Text('Wi-Fi'),
                ),
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text('Web / App'),
                ),
              ],
              selected: {_useDirectWifiQr},
              onSelectionChanged: (sel) =>
                  setState(() => _useDirectWifiQr = sel.first),
            ),
          ],
          const SizedBox(height: 14),
          _copyRow(
            theme,
            label: 'PAIRING CODE',
            value: session.code,
            onCopy: () => _copy(session.code, 'Pairing code'),
          ),
          if (session.lanQrPayload != null) ...[
            const SizedBox(height: 8),
            _copyRow(
              theme,
              label: 'DIRECT WI-FI LINK',
              value: session.lanBaseUrl!,
              onCopy: () => _copy(session.lanQrPayload!, 'Direct Wi-Fi link'),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            _useDirectWifiQr && hasLan
                ? 'Same Wi-Fi: scan with your phone camera or paste the link in QuellGram on another device to sync live.'
                : 'Scan with your phone camera to open QuellGram if installed, or the web companion with Sync ON.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: primaryBg,
                  foregroundColor: primaryFg,
                ),
                onPressed: _confirmAndGenerate,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Regenerate'),
              ),
              OutlinedButton.icon(
                onPressed: _openScanner,
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                label: const Text('Scan QR'),
              ),
              OutlinedButton.icon(
                onPressed: () => _showPullDialog(),
                icon: const Icon(Icons.wifi_find_rounded, size: 18),
                label: const Text('Paste Link'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFE05E63),
                  side: BorderSide(
                    color: const Color(0xFFE05E63).withValues(alpha: 0.45),
                  ),
                ),
                onPressed: _revokeSession,
                icon: const Icon(Icons.stop_circle_outlined, size: 18),
                label: const Text('Revoke'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _copyRow(
    ThemeData theme, {
    required String label,
    required String value,
    required VoidCallback onCopy,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 0.9,
                    fontSize: 10,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy',
            icon: const Icon(Icons.copy_rounded, size: 18),
            onPressed: onCopy,
          ),
        ],
      ),
    );
  }

  Widget _buildSyncedCard(
    ThemeData theme,
    Color primaryBg,
    Color primaryFg,
  ) {
    final res = _syncResult!;
    return Container(
      key: const ValueKey('link_synced'),
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFF4FC07B).withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PhoenixMascot(pose: PhoenixPose.full, size: 72),
          const SizedBox(height: 12),
          const Icon(
            Icons.verified_rounded,
            size: 40,
            color: Color(0xFF4FC07B),
          ),
          const SizedBox(height: 12),
          Text(
            'Devices synced cleanly',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${res.habits} habits & tasks · ${res.marks} marks · ${res.notes} notes · ${res.sessions} focus sessions.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Your local hidden notes were preserved safely.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 22),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: primaryBg,
              foregroundColor: primaryFg,
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

class _CountdownRingPainter extends CustomPainter {
  _CountdownRingPainter({
    required this.progress,
    required this.trackColor,
    required this.arcColor,
  });

  final double progress;
  final Color trackColor;
  final Color arcColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 4.0;
    final rect = Rect.fromLTWH(
      stroke,
      stroke,
      size.width - stroke * 2,
      size.height - stroke * 2,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(24));
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = trackColor;
    canvas.drawRRect(rrect, trackPaint);

    final path = Path()..addRRect(rrect);
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    final extract = metric.extractPath(0, math.max(0.01, metric.length * progress));
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = arcColor;
    canvas.drawPath(extract, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _CountdownRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.arcColor != arcColor ||
      oldDelegate.trackColor != trackColor;
}
