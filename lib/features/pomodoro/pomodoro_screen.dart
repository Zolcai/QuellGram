import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../core/brand/phoenix_mascot.dart';
import '../../core/data/models.dart';
import '../../core/state/app_state.dart';
import '../../core/widgets/motion_helpers.dart';
import '../link/link_device_screen.dart';
import 'flip_clock.dart';
import 'pomodoro_controller.dart';
import 'pomodoro_settings_sheet.dart';
import 'pomodoro_stats_sheet.dart';
import 'pomodoro_theme.dart';

/// S4: Pomodoro screen (black/white/grey by default, plus presets and custom
/// uploaded image theme with automatic readable font colour + override).
/// Includes full-screen landscape maximize matching the attached reference and
/// a thin Phoenix outline that slowly fills as focus progresses.
class PomodoroScreen extends StatefulWidget {
  const PomodoroScreen({super.key});

  @override
  State<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends State<PomodoroScreen>
    with WidgetsBindingObserver {
  PomodoroController? _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller == null) {
      final state = context.read<AppState>();
      _controller = PomodoroController(
        appState: state,
        prefs: state.prefs,
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller?.syncOnResume();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  Widget _iconBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    required PomodoroThemeSpec themeSpec,
    double size = 56,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: themeSpec.buttonColor,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, color: themeSpec.fontColor, size: 25),
          ),
        ),
      ),
    );
  }

  Future<void> _openFullscreen(
    PomodoroController c,
    AppState state,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _FullscreenPomodoroPage(
          controller: c,
          appState: state,
        ),
      ),
    );
  }

  void _showTagPicker(
    AppState state,
    PomodoroController c,
    PomodoroThemeSpec spec,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: spec.cardColor.withValues(alpha: 1.0),
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Select focus tag',
                style: TextStyle(
                  color: spec.fontColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ...state.pomodoroTags.map(
              (t) => ListTile(
                leading: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: spec.mutedColor,
                    shape: BoxShape.circle,
                  ),
                ),
                title: Text(t.name, style: TextStyle(color: spec.fontColor)),
                trailing: c.activeTag == t.name
                    ? Icon(Icons.check_rounded, color: spec.fontColor)
                    : null,
                onTap: () {
                  c.setTag(t.name);
                  Navigator.pop(ctx);
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showLinkHabitPicker(
    AppState state,
    PomodoroController c,
    PomodoroThemeSpec spec,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: spec.cardColor.withValues(alpha: 1.0),
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Link to task or habit',
                style: TextStyle(
                  color: spec.fontColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ListTile(
              title: Text('None', style: TextStyle(color: spec.mutedColor)),
              onTap: () {
                c.setLinkedHabit(null);
                Navigator.pop(ctx);
              },
            ),
            ...state.habits.map(
              (h) => ListTile(
                title: Text(h.name, style: TextStyle(color: spec.fontColor)),
                trailing: c.linkedHabitId == h.id
                    ? Icon(Icons.check_rounded, color: spec.fontColor)
                    : null,
                onTap: () {
                  c.setLinkedHabit(h.id);
                  Navigator.pop(ctx);
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _wrapBackground(AppState state, PomodoroThemeSpec spec, Widget child) {
    if (!spec.isImage || state.pomoCustomImagePath == null) {
      return ColoredBox(color: spec.bgColor, child: child);
    }
    final isLightFont = spec.fontColor.computeLuminance() > 0.5;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(
          File(state.pomoCustomImagePath!),
          fit: BoxFit.cover,
        ),
        // Soft readable scrim overlay
        ColoredBox(
          color: (isLightFont ? Colors.black : Colors.white)
              .withValues(alpha: 0.42),
        ),
        child,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller!;
    final state = context.watch<AppState>();
    final spec = PomodoroThemeSpec.resolve(state);
    final animate = effectiveAnimationsEnabled(context, state);

    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final displaySec =
            c.mode == TimerMode.stopwatch ? c.elapsedSeconds : c.remainingSeconds;
        final mins = displaySec ~/ 60;
        final secs = displaySec % 60;
        final isLandscape =
            MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

        return Scaffold(
          backgroundColor: spec.bgColor,
          body: _wrapBackground(
            state,
            spec,
            SafeArea(
              child: Column(
                children: [
                  // Top bar: balanced and overflow-proof on compact portrait phones
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 8, 4),
                    child: Row(
                      children: [
                        PopupMenuButton<TimerMode>(
                          color: spec.cardColor.withValues(alpha: 1.0),
                          tooltip: 'Switch mode',
                          initialValue: c.mode,
                          onSelected: c.setMode,
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: TimerMode.pomodoro,
                              child: Text(
                                'Pomodoro (Flip Clock)',
                                style: TextStyle(color: spec.fontColor),
                              ),
                            ),
                            PopupMenuItem(
                              value: TimerMode.stopwatch,
                              child: Text(
                                'Stopwatch',
                                style: TextStyle(color: spec.fontColor),
                              ),
                            ),
                            PopupMenuItem(
                              value: TimerMode.countdown,
                              child: Text(
                                'Countdown',
                                style: TextStyle(color: spec.fontColor),
                              ),
                            ),
                            PopupMenuItem(
                              value: TimerMode.intervals,
                              child: Text(
                                'Intervals',
                                style: TextStyle(color: spec.fontColor),
                              ),
                            ),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: spec.cardColor,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(color: spec.borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  c.phaseLabel,
                                  style: TextStyle(
                                    color: spec.mutedColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_drop_down_rounded,
                                  color: spec.mutedColor,
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Tag pill with thin Phoenix outline filling with focus!
                        Expanded(
                          child: Center(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(99),
                              onTap: () => _showTagPicker(state, c, spec),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: spec.cardColor,
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: spec.borderColor),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    PhoenixMascot(
                                      key: const Key('pomo_phoenix_outline'),
                                      pose: PhoenixPose.outlineFill,
                                      size: 20,
                                      color: spec.phoenixColor,
                                      accentColor: spec.phoenixColor,
                                      fillProgress: c.progressFraction,
                                      spreadWings: c.justCompleted,
                                      animate: animate,
                                    ),
                                    const SizedBox(width: 7),
                                    Flexible(
                                      child: Text(
                                        c.activeTag,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: spec.fontColor,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      color: spec.mutedColor,
                                      size: 16,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          key: const Key('pomo_maximize_btn'),
                          tooltip: 'Full-screen landscape',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.open_in_full_rounded,
                            color: spec.mutedColor,
                            size: 19,
                          ),
                          onPressed: () => _openFullscreen(c, state),
                        ),
                        PopupMenuButton<String>(
                          color: spec.cardColor.withValues(alpha: 1.0),
                          tooltip: 'Timer options',
                          icon: Icon(
                            Icons.more_vert_rounded,
                            color: spec.mutedColor,
                            size: 20,
                          ),
                          onSelected: (v) {
                            if (v == 'theme') {
                              PomodoroThemeSpec.showThemeSheet(context, state);
                            } else if (v == 'reset') {
                              c.reset();
                            } else if (v == 'skip') {
                              c.skip();
                            } else if (v == 'link') {
                              LinkDeviceScreen.open(context);
                            } else if (v == 'scan_qr') {
                              LinkDeviceScreen.open(
                                context,
                                openScannerImmediately: true,
                              );
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'theme',
                              child: ListTile(
                                dense: true,
                                leading: Icon(
                                  Icons.palette_outlined,
                                  color: spec.fontColor,
                                ),
                                title: Text(
                                  'Themes & image',
                                  style: TextStyle(color: spec.fontColor),
                                ),
                              ),
                            ),
                            PopupMenuItem(
                              value: 'link',
                              child: ListTile(
                                dense: true,
                                leading: Icon(
                                  Icons.devices_rounded,
                                  color: spec.fontColor,
                                ),
                                title: Text(
                                  'Link a Device',
                                  style: TextStyle(color: spec.fontColor),
                                ),
                              ),
                            ),
                            PopupMenuItem(
                              value: 'scan_qr',
                              child: ListTile(
                                dense: true,
                                leading: Icon(
                                  Icons.qr_code_scanner_rounded,
                                  color: spec.fontColor,
                                ),
                                title: Text(
                                  'Scan barcode / QR',
                                  style: TextStyle(color: spec.fontColor),
                                ),
                              ),
                            ),
                            PopupMenuItem(
                              value: 'reset',
                              child: ListTile(
                                dense: true,
                                leading: Icon(
                                  Icons.refresh_rounded,
                                  color: spec.fontColor,
                                ),
                                title: Text(
                                  'Reset timer',
                                  style: TextStyle(color: spec.fontColor),
                                ),
                              ),
                            ),
                            if (c.mode == TimerMode.pomodoro ||
                                c.mode == TimerMode.intervals)
                              PopupMenuItem(
                                value: 'skip',
                                child: ListTile(
                                  dense: true,
                                  leading: Icon(
                                    Icons.skip_next_rounded,
                                    color: spec.fontColor,
                                  ),
                                  title: Text(
                                    'Skip phase',
                                    style: TextStyle(color: spec.fontColor),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: c.mode == TimerMode.pomodoro
                        ? _buildFlipClockLayout(
                            c,
                            spec,
                            displaySec,
                            isLandscape,
                            animate,
                          )
                        : _buildRingModeLayout(
                            state,
                            c,
                            spec,
                            mins,
                            secs,
                            animate,
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFlipClockLayout(
    PomodoroController c,
    PomodoroThemeSpec spec,
    int totalSeconds,
    bool isLandscape,
    bool animate,
  ) {
    final hours = totalSeconds ~/ 3600;
    final mins = (totalSeconds % 3600) ~/ 60;
    final secs = totalSeconds % 60;
    final showHours = hours > 0;

    FlipClockCard buildCard(String v, Key key) => FlipClockCard(
          key: key,
          value: v,
          cardColor: spec.cardColor,
          digitColor: spec.fontColor,
          seamColor: spec.seamColor,
          borderColor: spec.borderColor,
          animate: animate,
        );

    final cards = <Widget>[
      if (showHours) buildCard(_two(hours), const ValueKey('flip_hh')),
      buildCard(_two(mins), const ValueKey('flip_mm')),
      buildCard(_two(secs), const ValueKey('flip_ss')),
    ];

    final loopDots = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(c.totalLoops.clamp(1, 8), (i) {
        final active = (i + 1) == c.currentLoop;
        final done = (i + 1) < c.currentLoop;
        return AnimatedContainer(
          duration: animate ? const Duration(milliseconds: 220) : Duration.zero,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: active ? 20 : 7,
          height: 7,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            color: active || done
                ? spec.fontColor
                : spec.mutedColor.withValues(alpha: 0.35),
          ),
        );
      }),
    );

    if (isLandscape) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 16, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        for (int i = 0; i < cards.length; i++) ...[
                          if (i > 0) SizedBox(width: showHours ? 10 : 14),
                          Expanded(child: cards[i]),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  loopDots,
                ],
              ),
            ),
            const SizedBox(width: 16),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _iconBtn(
                  icon: Icons.bar_chart_rounded,
                  tooltip: 'Stats',
                  themeSpec: spec,
                  onTap: () => PomodoroStatsSheet.show(context),
                ),
                const SizedBox(height: 14),
                Material(
                  color: spec.fontColor,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: c.toggleStartPause,
                    child: SizedBox(
                      width: 60,
                      height: 60,
                      child: Icon(
                        c.isRunning
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: spec.bgColor,
                        size: 30,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _iconBtn(
                  icon: Icons.tune_rounded,
                  tooltip: 'Settings',
                  themeSpec: spec,
                  onTap: () => PomodoroSettingsSheet.show(context, c),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: Column(
        children: [
          for (int i = 0; i < cards.length; i++) ...[
            if (i > 0) SizedBox(height: showHours ? 10 : 14),
            Expanded(child: SizedBox(width: double.infinity, child: cards[i])),
          ],
          const SizedBox(height: 14),
          loopDots,
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _iconBtn(
                icon: Icons.tune_rounded,
                tooltip: 'Settings',
                themeSpec: spec,
                onTap: () => PomodoroSettingsSheet.show(context, c),
              ),
              const SizedBox(width: 22),
              Material(
                color: spec.fontColor,
                borderRadius: BorderRadius.circular(22),
                elevation: 4,
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: c.toggleStartPause,
                  child: SizedBox(
                    width: 68,
                    height: 68,
                    child: Icon(
                      c.isRunning
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: spec.bgColor,
                      size: 34,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 22),
              _iconBtn(
                icon: Icons.bar_chart_rounded,
                tooltip: 'Stats',
                themeSpec: spec,
                onTap: () => PomodoroStatsSheet.show(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRingModeLayout(
    AppState state,
    PomodoroController c,
    PomodoroThemeSpec spec,
    int mins,
    int secs,
    bool animate,
  ) {
    final linkedName = state.habits
            .where((h) => h.id == c.linkedHabitId)
            .map((h) => h.name)
            .firstOrNull ??
        'No activity selected';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            children: [
              SizedBox(
                width: 224,
                height: 224,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: c.progressFraction,
                        strokeWidth: 12,
                        backgroundColor: spec.borderColor,
                        color: spec.fontColor,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PhoenixMascot(
                          pose: PhoenixPose.outlineFill,
                          size: 38,
                          color: spec.phoenixColor,
                          accentColor: spec.phoenixColor,
                          fillProgress: c.progressFraction,
                          spreadWings: c.justCompleted,
                          animate: animate,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_two(mins)}:${_two(secs)}',
                          style: TextStyle(
                            color: spec.fontColor,
                            fontSize: 40,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: spec.fontColor,
                      foregroundColor: spec.bgColor,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: c.toggleStartPause,
                    icon: Icon(
                      c.isRunning
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                    label: Text(
                      c.isRunning ? 'PAUSE' : 'START',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 12),
                  _iconBtn(
                    icon: Icons.tune_rounded,
                    tooltip: 'Settings',
                    size: 48,
                    themeSpec: spec,
                    onTap: () => PomodoroSettingsSheet.show(context, c),
                  ),
                  const SizedBox(width: 8),
                  _iconBtn(
                    icon: Icons.bar_chart_rounded,
                    tooltip: 'Stats',
                    size: 48,
                    themeSpec: spec,
                    onTap: () => PomodoroStatsSheet.show(context),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                decoration: BoxDecoration(
                  color: spec.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: spec.borderColor),
                ),
                child: Row(
                  children: [
                    for (final entry in const [
                      (TimerMode.stopwatch, Icons.timer_outlined, 'Stopwatch'),
                      (TimerMode.countdown, Icons.hourglass_bottom_rounded, 'Countdown'),
                      (TimerMode.intervals, Icons.timelapse_rounded, 'Intervals'),
                    ])
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => c.setMode(entry.$1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: c.mode == entry.$1
                                  ? spec.buttonColor
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  entry.$2,
                                  size: 20,
                                  color: c.mode == entry.$1
                                      ? spec.fontColor
                                      : spec.mutedColor,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  entry.$3,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: c.mode == entry.$1
                                        ? spec.fontColor
                                        : spec.mutedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: spec.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: spec.borderColor),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: state.pomodoroSessions.isEmpty
                          ? Text(
                              'No recent records',
                              style: TextStyle(color: spec.mutedColor),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: state.pomodoroSessions.take(3).map((s) {
                                final m = (s.durationSeconds / 60).ceil();
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 3),
                                  child: Row(
                                    children: [
                                      Text(
                                        s.tagName,
                                        style: TextStyle(
                                          color: spec.fontColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        '${m}m · ${DateFormat('HH:mm').format(s.endedAt)}',
                                        style: TextStyle(
                                          color: spec.mutedColor,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                    ),
                    Divider(height: 1, color: spec.borderColor),
                    InkWell(
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(16),
                      ),
                      onTap: () => _showLinkHabitPicker(state, c, spec),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.link_rounded, size: 16, color: spec.mutedColor),
                            const SizedBox(width: 8),
                            Text(
                              linkedName,
                              style: TextStyle(
                                color: c.linkedHabitId != null
                                    ? spec.fontColor
                                    : spec.mutedColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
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
}

/// Full-screen landscape flip-clock matching attached screenshot:
/// two giant flip cards side-by-side with stats, play, and settings stacked on
/// the right edge. Keeps screen on and locks landscape until closed.
class _FullscreenPomodoroPage extends StatefulWidget {
  const _FullscreenPomodoroPage({
    required this.controller,
    required this.appState,
  });

  final PomodoroController controller;
  final AppState appState;

  @override
  State<_FullscreenPomodoroPage> createState() => _FullscreenPomodoroPageState();
}

class _FullscreenPomodoroPageState extends State<_FullscreenPomodoroPage> {
  bool _showOverlayHint = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    try {
      WakelockPlus.enable();
    } catch (_) {}
    _scheduleHide();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showOverlayHint = false);
    });
  }

  void _revealBriefly() {
    setState(() => _showOverlayHint = !_showOverlayHint);
    if (_showOverlayHint) _scheduleHide();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    try {
      WakelockPlus.disable();
    } catch (_) {}
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final state = widget.appState;
    final animate = effectiveAnimationsEnabled(context, state);

    return AnimatedBuilder(
      animation: Listenable.merge([c, state]),
      builder: (ctx, _) {
        final spec = PomodoroThemeSpec.resolve(state);
        final displaySec =
            c.mode == TimerMode.stopwatch ? c.elapsedSeconds : c.remainingSeconds;
        final hours = displaySec ~/ 3600;
        final mins = (displaySec % 3600) ~/ 60;
        final secs = displaySec % 60;
        final showHours = hours > 0;

        final maxCards = <Widget>[
          if (showHours)
            FlipClockCard(
              key: const ValueKey('max_flip_hh'),
              value: _two(hours),
              cardColor: spec.cardColor,
              digitColor: spec.fontColor,
              seamColor: spec.seamColor,
              borderColor: spec.borderColor,
              animate: animate,
            ),
          FlipClockCard(
            key: const ValueKey('max_flip_mm'),
            value: _two(mins),
            cardColor: spec.cardColor,
            digitColor: spec.fontColor,
            seamColor: spec.seamColor,
            borderColor: spec.borderColor,
            animate: animate,
          ),
          FlipClockCard(
            key: const ValueKey('max_flip_ss'),
            value: _two(secs),
            cardColor: spec.cardColor,
            digitColor: spec.fontColor,
            seamColor: spec.seamColor,
            borderColor: spec.borderColor,
            animate: animate,
          ),
        ];

        // PURE FOCUS MODE: Hides ALL buttons, menus, stats, settings & chrome!
        // Only the giant flip-clock cards + hairline progress bar remain.
        // Tap screen once to reveal subtle Exit/Pause pill (auto-hides in 3s).
        final content = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _revealBriefly,
          onDoubleTap: c.toggleStartPause,
          child: Stack(
            fit: StackFit.expand,
            children: [
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Row(
                    children: [
                      for (int i = 0; i < maxCards.length; i++) ...[
                        if (i > 0) SizedBox(width: showHours ? 12 : 16),
                        Expanded(child: maxCards[i]),
                      ],
                    ],
                  ),
                ),
              ),
              // Hairline focus progress indicator along the very bottom edge
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 3,
                child: LinearProgressIndicator(
                  value: c.progressFraction,
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    spec.fontColor.withValues(alpha: 0.42),
                  ),
                ),
              ),
              // Subtle auto-hiding Exit + Play/Pause chip revealed only on tap
              AnimatedPositioned(
                duration: animate
                    ? const Duration(milliseconds: 240)
                    : Duration.zero,
                curve: Curves.easeOutCubic,
                top: _showOverlayHint ? 16 : -64,
                right: 20,
                child: AnimatedOpacity(
                  duration: animate
                      ? const Duration(milliseconds: 200)
                      : Duration.zero,
                  opacity: _showOverlayHint ? 1.0 : 0.0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: spec.buttonColor.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: spec.borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: c.isRunning ? 'Pause' : 'Start',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            c.isRunning
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: spec.fontColor,
                          ),
                          onPressed: () {
                            c.toggleStartPause();
                            _scheduleHide();
                          },
                        ),
                        IconButton(
                          tooltip: 'Exit focus mode',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.close_fullscreen_rounded,
                            color: spec.fontColor,
                            size: 20,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

        return Scaffold(
          backgroundColor: spec.bgColor,
          body: spec.isImage && state.pomoCustomImagePath != null
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(
                      File(state.pomoCustomImagePath!),
                      fit: BoxFit.cover,
                    ),
                    ColoredBox(
                      color: (spec.fontColor.computeLuminance() > 0.5
                              ? Colors.black
                              : Colors.white)
                          .withValues(alpha: 0.42),
                    ),
                    content,
                  ],
                )
              : content,
        );
      },
    );
  }
}
