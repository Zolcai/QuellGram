import 'package:flutter/material.dart';
import '../../core/brand/grove_logo.dart';
import '../../core/brand/phoenix_mascot.dart';
import '../../core/security/security_controller.dart';
import '../../core/theme/grove_theme.dart';

enum PinScreenMode { setup, verify, verifyHidden, change }

/// Minimalist, responsive PIN pad used for first-use setup, unlocking locked
/// notes, opening the Hidden Notes vault, and changing the PIN.
class PinLockScreen extends StatefulWidget {
  const PinLockScreen({
    super.key,
    required this.security,
    required this.mode,
    this.title,
    this.subtitle,
    this.allowBiometrics = false,
  });

  final SecurityController security;
  final PinScreenMode mode;
  final String? title;
  final String? subtitle;
  final bool allowBiometrics;

  /// Convenience helper: guarantees a PIN exists and verifies the user.
  static Future<bool> ensureUnlocked(
    BuildContext context, {
    required SecurityController security,
    bool forHiddenArea = false,
    bool allowBiometrics = false,
    String? title,
    String? subtitle,
  }) async {
    final mode = !security.hasPin
        ? PinScreenMode.setup
        : (forHiddenArea ? PinScreenMode.verifyHidden : PinScreenMode.verify);
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PinLockScreen(
          security: security,
          mode: mode,
          allowBiometrics: allowBiometrics && !forHiddenArea,
          title: title,
          subtitle: subtitle,
        ),
      ),
    );
    return result == true;
  }

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  static const int _pinLength = 4;
  String _entry = '';
  String _firstSetupPin = '';
  String _oldPinForChange = '';
  int _stage = 0; // setup: 0 enter, 1 confirm; change: 0 old, 1 new, 2 confirm
  String? _error;
  bool _busy = false;
  bool _bioAvailable = false;
  bool _eyesOpen = false;

  @override
  void initState() {
    super.initState();
    if (widget.allowBiometrics && widget.security.isDekUnlocked) {
      widget.security.canUseBiometrics().then((ok) {
        if (mounted && ok) setState(() => _bioAvailable = true);
      });
    }
  }

  String get _heading {
    if (widget.title != null && _stage == 0) return widget.title!;
    switch (widget.mode) {
      case PinScreenMode.setup:
        return _stage == 0 ? 'Set your 4-digit PIN' : 'Confirm your PIN';
      case PinScreenMode.verifyHidden:
        return 'Hidden Notes';
      case PinScreenMode.verify:
        return 'Enter your PIN';
      case PinScreenMode.change:
        if (_stage == 0) return 'Enter current PIN';
        if (_stage == 1) return 'Choose new 4-digit PIN';
        return 'Confirm new PIN';
    }
  }

  String get _hint {
    if (widget.subtitle != null && _stage == 0) return widget.subtitle!;
    switch (widget.mode) {
      case PinScreenMode.setup:
        return 'Your PIN encrypts locked and hidden notes offline. If you forget it, those notes cannot be recovered.';
      case PinScreenMode.verifyHidden:
        return 'PIN required. This area automatically locks again when you leave.';
      case PinScreenMode.verify:
        return 'Unlock encrypted content on this device.';
      case PinScreenMode.change:
        return 'Your encrypted notes stay safe — the key will be re-wrapped under your new PIN.';
    }
  }

  Future<void> _onDigit(String d) async {
    if (_busy || _entry.length >= _pinLength) return;
    setState(() {
      _error = null;
      _entry += d;
    });
    if (_entry.length == _pinLength) {
      await _submit();
    }
  }

  void _onBackspace() {
    if (_busy || _entry.isEmpty) return;
    setState(() {
      _error = null;
      _entry = _entry.substring(0, _entry.length - 1);
    });
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      switch (widget.mode) {
        case PinScreenMode.setup:
          if (_stage == 0) {
            setState(() {
              _firstSetupPin = _entry;
              _entry = '';
              _stage = 1;
            });
          } else {
            if (_entry != _firstSetupPin) {
              setState(() {
                _error = 'PINs did not match. Try again.';
                _entry = '';
                _stage = 0;
              });
            } else {
              await widget.security.setupPin(_entry);
              if (mounted) Navigator.pop(context, true);
            }
          }
          break;
        case PinScreenMode.verify:
        case PinScreenMode.verifyHidden:
          final ok = await widget.security.verifyPin(
            _entry,
            unlockHiddenArea: widget.mode == PinScreenMode.verifyHidden,
          );
          if (ok && mounted) {
            if (widget.mode == PinScreenMode.verifyHidden) {
              setState(() => _eyesOpen = true);
              final reduce = MediaQuery.disableAnimationsOf(context);
              if (!reduce) {
                await Future<void>.delayed(const Duration(milliseconds: 420));
              }
            }
            if (mounted) Navigator.pop(context, true);
          } else {
            setState(() {
              _error = 'Incorrect PIN.';
              _entry = '';
            });
          }
          break;
        case PinScreenMode.change:
          if (_stage == 0) {
            final ok = await widget.security.verifyPin(_entry);
            if (!ok) {
              setState(() {
                _error = 'Current PIN is incorrect.';
                _entry = '';
              });
            } else {
              setState(() {
                _oldPinForChange = _entry;
                _entry = '';
                _stage = 1;
              });
            }
          } else if (_stage == 1) {
            setState(() {
              _firstSetupPin = _entry;
              _entry = '';
              _stage = 2;
            });
          } else {
            if (_entry != _firstSetupPin) {
              setState(() {
                _error = 'New PINs did not match.';
                _entry = '';
                _stage = 1;
              });
            } else {
              final changed = await widget.security.changePin(
                oldPin: _oldPinForChange,
                newPin: _entry,
              );
              if (changed && mounted) {
                Navigator.pop(context, true);
              } else {
                setState(() {
                  _error = 'Could not update PIN.';
                  _entry = '';
                });
              }
            }
          }
          break;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _tryBiometrics() async {
    final ok = await widget.security.authenticateWithBiometrics();
    if (ok && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    final header = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.mode == PinScreenMode.verifyHidden)
          PhoenixMascot(
            key: const Key('hidden_sleeping_phoenix'),
            pose: PhoenixPose.sleeping,
            size: 76,
            color: theme.brightness == Brightness.dark
                ? const Color(0xFFF5EBD5)
                : GroveTheme.brandGreen,
            accentColor: const Color(0xFFD98A4E),
            eyesOpen: _eyesOpen,
            animate: !MediaQuery.disableAnimationsOf(context),
          )
        else
          const QuietGramLogo(size: 52),
        const SizedBox(height: 16),
        Text(
          _heading,
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Text(
            _hint,
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
        if (widget.mode == PinScreenMode.setup) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: GroveTheme.statusSkipped.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: GroveTheme.statusSkipped.withValues(alpha: 0.45),
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 16,
                  color: GroveTheme.statusSkipped,
                ),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Forgotten PIN = locked/hidden notes cannot be recovered.',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_pinLength, (i) {
            final filled = i < _entry.length;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              margin: const EdgeInsets.symmetric(horizontal: 10),
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? theme.colorScheme.primary : Colors.transparent,
                border: Border.all(
                  color: _error != null
                      ? GroveTheme.statusNotDone
                      : (filled
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline),
                  width: 1.8,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 20,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : (_error != null
                  ? Text(
                      _error!,
                      style: const TextStyle(
                        color: GroveTheme.statusNotDone,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : null),
        ),
      ],
    );

    final keypad = SizedBox(
      width: 264,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final row in const [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: row
                    .map(
                      (d) => _KeyButton(
                        label: d,
                        onTap: () => _onDigit(d),
                      ),
                    )
                    .toList(),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _bioAvailable
                  ? _KeyButton(
                      icon: Icons.fingerprint_rounded,
                      onTap: _tryBiometrics,
                    )
                  : const SizedBox(width: 72, height: 60),
              _KeyButton(label: '0', onTap: () => _onDigit('0')),
              _KeyButton(
                icon: Icons.backspace_outlined,
                onTap: _onBackspace,
              ),
            ],
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context, false),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: isLandscape
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(child: header),
                      const SizedBox(width: 48),
                      keypad,
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      header,
                      const SizedBox(height: 18),
                      keypad,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({this.label, this.icon, required this.onTap});
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          width: 72,
          height: 60,
          child: Center(
            child: label != null
                ? Text(
                    label!,
                    style: theme.textTheme.titleLarge?.copyWith(fontSize: 22),
                  )
                : Icon(icon, size: 24),
          ),
        ),
      ),
    );
  }
}
