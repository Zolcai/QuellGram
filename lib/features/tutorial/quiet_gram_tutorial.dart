import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/brand/grove_logo.dart';
import '../../core/brand/phoenix_mascot.dart';
import '../../core/data/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/color_utils.dart';
import '../../core/theme/grove_theme.dart';
import '../../core/widgets/motion_helpers.dart';
import '../../core/widgets/status_glyph.dart';

/// Animated, non-repetitive first-time beginner tutorial covering every
/// Quiet Gram feature once. Persisted via AppState.markTutorialSeen() so it
/// never repeats automatically; users can replay it from To-Do Help (?).
class QuietGramTutorialScreen extends StatefulWidget {
  const QuietGramTutorialScreen({
    super.key,
    required this.onComplete,
    this.isReplay = false,
  });

  final VoidCallback onComplete;
  final bool isReplay;

  @override
  State<QuietGramTutorialScreen> createState() =>
      _QuietGramTutorialScreenState();
}

class _TutorialStepSpec {
  const _TutorialStepSpec({
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.points,
  });

  final String title;
  final String subtitle;
  final Color accent;
  final List<_TutorialPoint> points;
}

class _TutorialPoint {
  const _TutorialPoint(this.icon, this.label, this.detail);
  final IconData icon;
  final String label;
  final String detail;
}

class _QuietGramTutorialScreenState extends State<QuietGramTutorialScreen>
    with TickerProviderStateMixin {
  static const _steps = <_TutorialStepSpec>[
    _TutorialStepSpec(
      title: 'Welcome to Quiet Gram',
      subtitle: 'Your calm, 100% offline space for habits, notes, and focus.',
      accent: Color(0xFF4F8A68),
      points: [
        _TutorialPoint(Icons.check_circle_outline_rounded, 'To-Do',
            'Plan daily habits & tasks with optional times.'),
        _TutorialPoint(Icons.grid_on_rounded, 'Tracker',
            'Monthly habit grid synced automatically with To-Do.'),
        _TutorialPoint(Icons.sticky_note_2_outlined, 'Notes',
            'Rich notes with folders, lock & hidden vault.'),
        _TutorialPoint(Icons.timer_outlined, 'Pomodoro',
            'Flip-clock focus timer & distraction-free mode.'),
        _TutorialPoint(Icons.bar_chart_rounded, 'Progress',
            'Daily/monthly charts, focus stats & Phoenix growth.'),
      ],
    ),
    _TutorialStepSpec(
      title: 'Status Marks & Tap Cycle',
      subtitle: 'Tap the glowing circle below to practice each status.',
      accent: Color(0xFF4F8A68),
      points: [
        _TutorialPoint(Icons.check_rounded, 'Green tick — Done',
            'Counts as completed toward your %.'),
        _TutorialPoint(Icons.close_rounded, 'Red cross — Cancel / Not done',
            'Counts as missed in your %.'),
        _TutorialPoint(Icons.remove_rounded, 'Yellow dash — Skip today',
            'Excluded from %. No penalty.'),
        _TutorialPoint(Icons.circle, 'Blue dot — Repeat next day',
            'Copies once to tomorrow (max 2 stacked). Triggers only if left selected.'),
      ],
    ),
    _TutorialStepSpec(
      title: 'Daily To-Do List',
      subtitle: 'Keep today clear, timed, and easy to finish.',
      accent: Color(0xFF4F8A68),
      points: [
        _TutorialPoint(Icons.schedule_rounded, 'Optional Time',
            'Timed items show a clock badge and sort automatically first.'),
        _TutorialPoint(Icons.date_range_rounded, 'Day Strip (MO–SU)',
            'Swipe days or use Search, Filter & Calendar to jump anywhere.'),
        _TutorialPoint(Icons.done_all_rounded, 'Mark all done',
            'Finish every item to watch your Phoenix take flight.'),
      ],
    ),
    _TutorialStepSpec(
      title: 'Monthly Tracker',
      subtitle: 'See consistency at a glance in portrait or landscape.',
      accent: Color(0xFF4CA6A8),
      points: [
        _TutorialPoint(Icons.sync_rounded, 'Habits auto-sync',
            'Tasks stay in To-Do; habits & marks mirror both ways live.'),
        _TutorialPoint(Icons.splitscreen_rounded, 'Split postponed box',
            'A carried-over blue-dot day splits its cell in two (max 2).'),
        _TutorialPoint(Icons.screen_rotation_rounded, 'Rotate & reflect',
            'Fixed names while dates scroll, 100% flame feather & monthly report.'),
      ],
    ),
    _TutorialStepSpec(
      title: 'Notes & Privacy',
      subtitle: 'Write freely, organize neatly, lock what matters.',
      accent: Color(0xFFD4A373),
      points: [
        _TutorialPoint(Icons.format_bold_rounded, 'Rich editor',
            'Bold, italic, underline, fonts, highlight, lists & checklists.'),
        _TutorialPoint(Icons.folder_outlined, 'Safe categories & trash',
            'Deleting a folder keeps its notes. Deleted notes can be restored.'),
        _TutorialPoint(Icons.lock_outline_rounded, 'Lock & Hide',
            'Locked notes hide previews. Hidden notes vanish from lists & search.'),
      ],
    ),
    _TutorialStepSpec(
      title: 'Pomodoro & Progress',
      subtitle: 'Build deep focus and watch your momentum grow.',
      accent: Color(0xFF8C9EFF),
      points: [
        _TutorialPoint(Icons.flip_rounded, '4 focus modes (25/5/15)',
            'Pomodoro, Stopwatch, Countdown & Intervals with custom photo themes.'),
        _TutorialPoint(Icons.fullscreen_rounded, 'Pure-focus Maximize',
            'Hides every button in landscape. Tap once for controls, double-tap to pause.'),
        _TutorialPoint(Icons.auto_awesome_rounded, 'Growing Phoenix',
            'Evolves Ashes → Egg → Chick → Phoenix as monthly % climbs.'),
      ],
    ),
    _TutorialStepSpec(
      title: 'Customize, PIN & Backup',
      subtitle: 'Everything stays on your device — you are in control.',
      accent: Color(0xFFCDB993),
      points: [
        _TutorialPoint(Icons.palette_outlined, 'Your colours & theme',
            'Pick a colour wheel accent per section. Text stays readable automatically.'),
        _TutorialPoint(Icons.motion_photos_on_rounded, 'Progress 3-dot menu',
            'Switch Dark/Light theme, turn Animation on/off, or open Hidden Notes.'),
        _TutorialPoint(Icons.shield_outlined, 'PIN warning',
            'Locked & hidden notes are encrypted. Forgetting your PIN may lose them.'),
        _TutorialPoint(Icons.save_alt_rounded, 'Encrypted .grove backup',
            'Export and restore all your offline data anytime.'),
      ],
    ),
    _TutorialStepSpec(
      title: 'Link a Device (Local Wi-Fi)',
      subtitle: 'Connect phone, tablet, and laptop privately — zero cloud.',
      accent: Color(0xFF4FC07B),
      points: [
        _TutorialPoint(Icons.more_vert_rounded, 'Open Link a Device',
            'Find it in the three-dot menu across To-Do, Notes, Pomodoro, Progress & Tracker.'),
        _TutorialPoint(Icons.verified_user_outlined, 'Confirm before generating',
            'No barcode appears until you tap "Yes, generate barcode".'),
        _TutorialPoint(Icons.wifi_rounded, 'Direct Wi-Fi sync',
            'Scan or paste the temporary 2-minute link to mirror habits, marks & notes. Hidden notes stay private.'),
      ],
    ),
  ];

  late final PageController _pageCtrl;
  late final AnimationController _ambientCtrl;
  int _page = 0;
  EntryStatus _demoStatus = EntryStatus.unmarked;
  Timer? _demoTimer;
  bool _userTappedDemo = false;

  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController();
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.read<AppState>();
    final animate = effectiveAnimationsEnabled(context, state);
    if (animate) {
      if (!_ambientCtrl.isAnimating) _ambientCtrl.repeat();
      _ensureDemoTimer();
    } else {
      _ambientCtrl.stop();
      _demoTimer?.cancel();
      _demoTimer = null;
    }
  }

  void _ensureDemoTimer() {
    _demoTimer ??= Timer.periodic(const Duration(milliseconds: 1450), (_) {
      if (!mounted || _page != 1 || _userTappedDemo) return;
      setState(() => _demoStatus = _nextCycle(_demoStatus));
    });
  }

  EntryStatus _nextCycle(EntryStatus current) {
    switch (current) {
      case EntryStatus.unmarked:
        return EntryStatus.done;
      case EntryStatus.done:
        return EntryStatus.notDone;
      case EntryStatus.notDone:
        return EntryStatus.skipped;
      case EntryStatus.skipped:
        return EntryStatus.postponed;
      case EntryStatus.postponed:
        return EntryStatus.unmarked;
    }
  }

  @override
  void dispose() {
    _demoTimer?.cancel();
    _ambientCtrl.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  void _goTo(int next, bool animate) {
    final target = next.clamp(0, _steps.length - 1);
    if (animate) {
      _pageCtrl.animateToPage(
        target,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    } else {
      _pageCtrl.jumpToPage(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final animate = effectiveAnimationsEnabled(context, state);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final spec = _steps[_page];
    final accent = ColorUtils.ensureVisibleAccent(
      spec.accent,
      theme.colorScheme.surface,
    );
    final onAccent = ColorUtils.readableOn(accent);
    final isLast = _page == _steps.length - 1;
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    final bgTop = isDark
        ? Color.lerp(const Color(0xFF0E1712), accent, 0.14)!
        : Color.lerp(const Color(0xFFF6F3EC), accent, 0.08)!;
    final bgBottom = isDark
        ? const Color(0xFF0C0F0D)
        : const Color(0xFFFAF8F3);

    return Scaffold(
      body: AnimatedContainer(
        duration: animate ? const Duration(milliseconds: 420) : Duration.zero,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [bgTop, bgBottom],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Top bar: step count + Skip
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 12, 4),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.2 : 0.14),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        '${_page + 1} / ${_steps.length}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      key: const Key('tutorial_skip_btn'),
                      onPressed: widget.onComplete,
                      child: Text(
                        widget.isReplay ? 'Close' : 'Skip',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: theme.textTheme.bodySmall?.color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Main swipeable pages
              Expanded(
                child: PageView.builder(
                  controller: _pageCtrl,
                  itemCount: _steps.length,
                  onPageChanged: (idx) {
                    setState(() {
                      _page = idx;
                      if (idx == 1) _userTappedDemo = false;
                    });
                  },
                  itemBuilder: (ctx, idx) {
                    final step = _steps[idx];
                    final stepAccent = ColorUtils.ensureVisibleAccent(
                      step.accent,
                      theme.colorScheme.surface,
                    );
                    final hero = _buildHero(idx, stepAccent, isDark, animate);
                    final copy = _buildCopy(step, stepAccent, theme, isDark);

                    if (isLandscape) {
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 920),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Expanded(flex: 5, child: Center(child: hero)),
                                const SizedBox(width: 24),
                                Expanded(
                                  flex: 6,
                                  child: SingleChildScrollView(child: copy),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                          child: Column(
                            children: [
                              hero,
                              const SizedBox(height: 18),
                              copy,
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Bottom progress dots + Back / Next controls
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_steps.length, (i) {
                        final active = i == _page;
                        return AnimatedContainer(
                          duration: animate
                              ? const Duration(milliseconds: 240)
                              : Duration.zero,
                          margin: const EdgeInsets.symmetric(horizontal: 3.5),
                          width: active ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: active
                                ? accent
                                : theme.dividerColor.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        if (_page > 0)
                          OutlinedButton(
                            key: const Key('tutorial_back_btn'),
                            onPressed: () => _goTo(_page - 1, animate),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(92, 48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text('Back'),
                          )
                        else
                          const SizedBox(width: 92),
                        const Spacer(),
                        FilledButton.icon(
                          key: const Key('tutorial_next_btn'),
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: onAccent,
                            minimumSize: const Size(156, 48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: isLast
                              ? widget.onComplete
                              : () => _goTo(_page + 1, animate),
                          icon: Icon(
                            isLast
                                ? Icons.check_rounded
                                : Icons.arrow_forward_rounded,
                            size: 18,
                          ),
                          label: Text(
                            isLast
                                ? (widget.isReplay ? 'Done' : 'Get started')
                                : 'Next',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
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

  Widget _buildCopy(
    _TutorialStepSpec step,
    Color accent,
    ThemeData theme,
    bool isDark,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          step.title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          step.subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.textTheme.bodySmall?.color,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 16),
        for (final p in step.points)
          Container(
            margin: const EdgeInsets.only(bottom: 9),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface.withValues(
                alpha: isDark ? 0.72 : 0.9,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.55),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: _pointTintColor(p.icon, accent).withValues(
                      alpha: isDark ? 0.18 : 0.12,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    p.icon,
                    size: 17,
                    color: _pointTintColor(p.icon, accent),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.label,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        p.detail,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.3,
                          color: theme.textTheme.bodySmall?.color,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (step.title == 'Status Marks & Tap Cycle')
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Score % = Done ÷ (Done + Not done + Unmarked past). Skipped, postponed & future entries don’t count.',
              style: TextStyle(
                fontSize: 11.5,
                fontStyle: FontStyle.italic,
                color: theme.textTheme.bodySmall?.color,
              ),
            ),
          ),
      ],
    );
  }

  Color _pointTintColor(IconData icon, Color fallback) {
    if (icon == Icons.check_rounded) return GroveTheme.statusDone;
    if (icon == Icons.close_rounded) return GroveTheme.statusNotDone;
    if (icon == Icons.remove_rounded) return GroveTheme.statusSkipped;
    if (icon == Icons.circle) return GroveTheme.statusPostponed;
    return fallback;
  }

  Widget _buildHero(int index, Color accent, bool isDark, bool animate) {
    return AnimatedBuilder(
      animation: _ambientCtrl,
      builder: (_, _) {
        final t = animate ? _ambientCtrl.value : 0.25;
        final pulse = (0.5 - (t - 0.5).abs()) * 2; // 0..1..0

        return Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 204),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF141B17).withValues(alpha: 0.9)
                : Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: switch (index) {
            0 => _heroWelcome(accent, pulse, animate),
            1 => _heroStatusDemo(accent, pulse, animate),
            2 => _heroTodo(accent, pulse, isDark, animate),
            3 => _heroTracker(accent, t, isDark),
            4 => _heroNotes(accent, pulse, isDark),
            5 => _heroPomodoroProgress(accent, pulse, isDark, animate),
            6 => _heroSecurity(accent, pulse, isDark),
            _ => _heroLinkDevice(accent, pulse, isDark, animate),
          },
        );
      },
    );
  }

  Widget _heroLinkDevice(
    Color accent,
    double pulse,
    bool isDark,
    bool animate,
  ) {
    final glowScale = animate ? 0.94 + (pulse * 0.12) : 1.0;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: glowScale,
              child: Container(
                width: 118,
                height: 118,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: accent.withValues(alpha: 0.38),
                    width: 2,
                  ),
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.phone_android_rounded, size: 34, color: accent),
                const SizedBox(width: 8),
                Icon(
                  Icons.qr_code_2_rounded,
                  size: 48,
                  color: isDark ? GroveTheme.brandBeige : GroveTheme.brandGreen,
                ),
                const SizedBox(width: 8),
                Icon(Icons.laptop_rounded, size: 34, color: accent),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            '256-bit local key · 2 min expiry',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ),
      ],
    );
  }

  Widget _heroWelcome(Color accent, double pulse, bool animate) {
    const dockItems = [
      (Icons.check_circle_rounded, 'To-Do'),
      (Icons.grid_on_rounded, 'Tracker'),
      (Icons.sticky_note_2_rounded, 'Notes'),
      (Icons.timer_rounded, 'Focus'),
      (Icons.bar_chart_rounded, 'Stats'),
    ];
    final activeIdx = animate ? ((_ambientCtrl.value * 5).floor() % 5) : 0;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.scale(
              scale: 0.97 + pulse * 0.05,
              child: const QuietGramLogo(size: 74),
            ),
            const SizedBox(width: 14),
            Transform.translate(
              offset: Offset(0, animate ? -pulse * 6 : 0),
              child: PhoenixMascot(
                pose: PhoenixPose.flying,
                size: 58,
                color: const Color(0xFFF5EBD5),
                accentColor: const Color(0xFFE86A33),
                animate: animate,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: List.generate(dockItems.length, (i) {
              final lit = i == activeIdx;
              return Expanded(
                child: AnimatedContainer(
                  duration: animate
                      ? const Duration(milliseconds: 260)
                      : Duration.zero,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
                  decoration: BoxDecoration(
                    color: lit ? accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        dockItems[i].$1,
                        size: 16,
                        color: lit ? ColorUtils.readableOn(accent) : accent,
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          dockItems[i].$2,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: lit ? ColorUtils.readableOn(accent) : accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _heroStatusDemo(Color accent, double pulse, bool animate) {
    final label = switch (_demoStatus) {
      EntryStatus.unmarked => 'Empty — tap to try',
      EntryStatus.done => '1 / 4 · Done',
      EntryStatus.notDone => '2 / 4 · Cancel / Not done',
      EntryStatus.skipped => '3 / 4 · Skip today',
      EntryStatus.postponed => '4 / 4 · Repeat next day',
    };
    final ringColor = switch (_demoStatus) {
      EntryStatus.unmarked => accent,
      EntryStatus.done => GroveTheme.statusDone,
      EntryStatus.notDone => GroveTheme.statusNotDone,
      EntryStatus.skipped => GroveTheme.statusSkipped,
      EntryStatus.postponed => GroveTheme.statusPostponed,
    };

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        InkResponse(
          key: const Key('tutorial_status_demo_btn'),
          radius: 46,
          onTap: () => setState(() {
            _userTappedDemo = true;
            _demoStatus = _nextCycle(_demoStatus);
          }),
          child: AnimatedContainer(
            duration:
                animate ? const Duration(milliseconds: 260) : Duration.zero,
            width: 82 + pulse * 4,
            height: 82 + pulse * 4,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ringColor.withValues(alpha: 0.14),
              border: Border.all(
                color: ringColor.withValues(alpha: 0.55),
                width: 2,
              ),
            ),
            child: Center(
              child: StatusCircleGlyph(
                status: _demoStatus,
                size: 46,
                animate: animate,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: ringColor,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            StatusCircleGlyph(status: EntryStatus.unmarked, size: 18),
            Icon(Icons.chevron_right_rounded, size: 14),
            StatusCircleGlyph(status: EntryStatus.done, size: 18),
            Icon(Icons.chevron_right_rounded, size: 14),
            StatusCircleGlyph(status: EntryStatus.notDone, size: 18),
            Icon(Icons.chevron_right_rounded, size: 14),
            StatusCircleGlyph(status: EntryStatus.skipped, size: 18),
            Icon(Icons.chevron_right_rounded, size: 14),
            StatusCircleGlyph(status: EntryStatus.postponed, size: 18),
          ],
        ),
      ],
    );
  }

  Widget _heroTodo(Color accent, double pulse, bool isDark, bool animate) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Mini MO-SU strip
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(7, (i) {
            final selected = i == 2;
            return Container(
              width: 32,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: selected
                    ? accent
                    : accent.withValues(alpha: isDark ? 0.12 : 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                kDayCodes[i],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? ColorUtils.readableOn(accent) : accent,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        _miniTodoRow('Morning run', '6:30 AM', EntryStatus.done, accent, isDark),
        const SizedBox(height: 7),
        _miniTodoRow('Read 20 pages', '8:00 PM', EntryStatus.unmarked, accent, isDark),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: animate ? (0.45 + pulse * 0.45) : 0.65,
                  minHeight: 6,
                  backgroundColor: accent.withValues(alpha: 0.18),
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
            ),
            const SizedBox(width: 8),
            PhoenixFeather(
              size: 18,
              color: accent,
              isFlame: pulse > 0.6,
            ),
          ],
        ),
      ],
    );
  }

  Widget _miniTodoRow(
    String name,
    String time,
    EntryStatus status,
    Color accent,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.schedule_rounded, size: 11, color: accent),
                const SizedBox(width: 3),
                Text(
                  time,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
          StatusCircleGlyph(status: status, size: 20),
        ],
      ),
    );
  }

  Widget _heroTracker(Color accent, double t, bool isDark) {
    final rows = [
      ('Hydrate', [EntryStatus.done, EntryStatus.done, EntryStatus.done, EntryStatus.done], '100%'),
      ('Stretch', [EntryStatus.done, EntryStatus.skipped, EntryStatus.postponed, EntryStatus.done], '75%'),
    ];
    final highlightCol = (t * 4).floor() % 4;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            const SizedBox(width: 62),
            for (int c = 0; c < 4; c++)
              Expanded(
                child: Text(
                  kDayCodes[c],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: c == highlightCol ? accent : Colors.grey,
                  ),
                ),
              ),
            const SizedBox(
              width: 60,
              child: Text(
                'Result',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final row in rows) ...[
          Row(
            children: [
              SizedBox(
                width: 62,
                child: Text(
                  row.$1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (int c = 0; c < 4; c++)
                Expanded(
                  child: Container(
                    height: 36,
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1A221D)
                          : const Color(0xFFEBE8E0),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: c == highlightCol
                            ? accent
                            : Colors.transparent,
                        width: 1.4,
                      ),
                    ),
                    child: (row.$1 == 'Stretch' && c == 2)
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              StatusCircleGlyph(
                                status: EntryStatus.postponed,
                                size: 11,
                              ),
                              SizedBox(width: 2),
                              StatusCircleGlyph(
                                status: EntryStatus.done,
                                size: 11,
                              ),
                            ],
                          )
                        : Center(
                            child: StatusCircleGlyph(
                              status: row.$2[c],
                              size: 18,
                            ),
                          ),
                  ),
                ),
              SizedBox(
                width: 60,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        row.$3,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: row.$3 == '100%' ? GroveTheme.statusDone : accent,
                        ),
                      ),
                      if (row.$3 == '100%')
                        const PhoenixFeather(size: 12, isFlame: true),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }

  Widget _heroNotes(Color accent, double pulse, bool isDark) {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.16 : 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: 0.4)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Pinned idea',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    SizedBox(width: 4),
                    PhoenixFeather(size: 14, isFlame: true),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  '☑ Morning walk\n☑ Outline book\nB  I  U  •  List',
                  style: TextStyle(fontSize: 11, height: 1.5),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.black.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Transform.scale(
                  scale: 0.96 + pulse * 0.06,
                  child: Icon(Icons.lock_rounded, size: 28, color: accent),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Locked / Hidden',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Encrypted · No preview',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _heroPomodoroProgress(
    Color accent,
    double pulse,
    bool isDark,
    bool animate,
  ) {
    final stages = [
      (PhoenixPose.ashes, 'Ashes'),
      (PhoenixPose.egg, 'Egg'),
      (PhoenixPose.chick, 'Chick'),
      (PhoenixPose.full, 'Phoenix'),
    ];
    final activeStage =
        animate ? ((_ambientCtrl.value * 4).floor() % 4) : 3;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _miniFlipCard('25'),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                ':',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
              ),
            ),
            _miniFlipCard('00'),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(stages.length, (i) {
            final lit = i == activeStage;
            return AnimatedOpacity(
              duration:
                  animate ? const Duration(milliseconds: 240) : Duration.zero,
              opacity: lit ? 1.0 : 0.42,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PhoenixMascot(
                    pose: stages[i].$1,
                    size: lit ? 40 : 32,
                    color: const Color(0xFFF5EBD5),
                    accentColor: const Color(0xFFE86A33),
                    animate: animate && lit,
                  ),
                  Text(
                    stages[i].$2,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: lit ? FontWeight.w800 : FontWeight.w500,
                      color: lit ? accent : null,
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _miniFlipCard(String value) {
    return Container(
      width: 68,
      height: 62,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24),
      ),
      child: Text(
        value,
        style: const TextStyle(
          color: Color(0xFFEFEFEF),
          fontSize: 32,
          fontWeight: FontWeight.w900,
          letterSpacing: 1,
        ),
      ),
    );
  }

  Widget _heroSecurity(Color accent, double pulse, bool isDark) {
    final icons = [
      (Icons.palette_rounded, 'Colour'),
      (Icons.dark_mode_rounded, 'Theme'),
      (Icons.animation_rounded, 'Motion'),
      (Icons.shield_rounded, 'PIN'),
      (Icons.backup_rounded, 'Backup'),
    ];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        PhoenixMascot(
          pose: PhoenixPose.full,
          size: 56,
          color: const Color(0xFFF5EBD5),
          accentColor: const Color(0xFFE86A33),
          animate: false,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: List.generate(icons.length, (i) {
            final lift = i.isEven ? pulse * 3 : (1 - pulse) * 3;
            return Transform.translate(
              offset: Offset(0, -lift),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.16 : 0.12),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icons[i].$1, size: 14, color: accent),
                    const SizedBox(width: 4),
                    Text(
                      icons[i].$2,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: accent,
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
  }
}
