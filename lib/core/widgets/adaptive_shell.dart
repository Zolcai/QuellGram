import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../brand/grove_logo.dart';
import '../state/app_state.dart';
import '../theme/grove_theme.dart';
import 'motion_helpers.dart';
import 'notification_permission_dialog.dart';
import '../../features/link/link_service.dart';
import '../../features/todo/todo_screen.dart';
import '../../features/tracker/tracker_screen.dart';
import '../../features/notes/notes_screen.dart';
import '../../features/pomodoro/pomodoro_screen.dart';
import '../../features/progress/progress_screen.dart';

/// Responsive navigation shell for QuellGram:
/// - Compact portrait phone (< 680px): Gradient animated bottom dock
/// - Landscape / tablet / laptop (>= 680px): NavigationRail with gradient icons
/// - Fully rotatable on ALL sections including Monthly Tracker!
class AdaptiveShell extends StatefulWidget {
  const AdaptiveShell({super.key});

  @override
  State<AdaptiveShell> createState() => _AdaptiveShellState();
}

class _AdaptiveShellState extends State<AdaptiveShell> {
  int _index = 0;

  static const _sections = AppSection.values;

  static const _screens = <Widget>[
    TodoScreen(),
    TrackerScreen(),
    NotesScreen(),
    PomodoroScreen(),
    ProgressScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<AppState>();
      LiveSyncManager.instance.tryRestorePeer(state, state.prefs);
      NotificationPermissionDialog.maybeShow(context, state.prefs);
    });
  }

  void _selectTab(int next) {
    if (next == _index) return;
    setState(() => _index = next);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final animate = effectiveAnimationsEnabled(context, state);
    final activeSection = _sections[_index];
    final isPomodoro = activeSection == AppSection.pomodoro;
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= 680;
    final extendedRail = width >= 1120;
    final accent = state.accentForSection(activeSection);
    final secondaryGradient = isPomodoro
        ? const Color(0xFFB5B5B5)
        : Color.lerp(accent, const Color(0xFFF5EBD5), 0.55)!;

    final sectionTheme = isPomodoro
        ? GroveTheme.buildTheme(isDark: true, seedAccent: GroveTheme.pomoDigit)
            .copyWith(
              scaffoldBackgroundColor: GroveTheme.pomoBlack,
              navigationRailTheme: const NavigationRailThemeData(
                backgroundColor: GroveTheme.pomoCardDark,
                indicatorColor: GroveTheme.pomoCardLight,
                selectedIconTheme: IconThemeData(color: GroveTheme.pomoWhite),
                unselectedIconTheme: IconThemeData(color: GroveTheme.pomoGrey),
                selectedLabelTextStyle: TextStyle(
                  color: GroveTheme.pomoWhite,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelTextStyle: TextStyle(
                  color: GroveTheme.pomoGrey,
                ),
              ),
            )
        : GroveTheme.buildTheme(
            isDark: state.isDarkMode,
            seedAccent: accent,
          );

    final dockItems = <(IconData, IconData, String, Color)>[
      (Icons.check_box_outlined, Icons.check_box_rounded, 'To-Do', state.todoColor),
      (Icons.grid_on_outlined, Icons.grid_on_rounded, 'Tracker', state.trackerColor),
      (Icons.sticky_note_2_outlined, Icons.sticky_note_2_rounded, 'Notes', state.notesColor),
      (Icons.timer_outlined, Icons.timer_rounded, 'Pomodoro', GroveTheme.pomoWhite),
      (Icons.insights_outlined, Icons.insights_rounded, 'Progress', state.progressColor),
    ];

    final activePage = animate
        ? AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.985, end: 1.0).animate(anim),
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.015),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey(_index),
              child: _screens[_index],
            ),
          )
        : _screens[_index];

    final bodyContent = isPomodoro
        ? activePage
        : AmbientGradientBackground(
            accentColor: accent,
            animate: animate,
            child: activePage,
          );

    return Theme(
      data: sectionTheme,
      child: Scaffold(
        body: useRail
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: _index,
                    extended: extendedRail,
                    labelType: extendedRail
                        ? NavigationRailLabelType.none
                        : NavigationRailLabelType.all,
                    leading: Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 18),
                      child: extendedRail
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const QuietGramLogo(size: 32),
                                const SizedBox(width: 10),
                                Text(
                                  'QuellGram',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 17,
                                    color: isPomodoro
                                        ? GroveTheme.pomoWhite
                                        : sectionTheme.colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            )
                          : const QuietGramLogo(size: 34),
                    ),
                    onDestinationSelected: _selectTab,
                    destinations: List.generate(dockItems.length, (i) {
                      final (outline, filled, label, itemAccent) = dockItems[i];
                      return NavigationRailDestination(
                        icon: MorphDockIcon(
                          outlineIcon: outline,
                          filledIcon: filled,
                          selected: false,
                          animate: animate,
                          color: isPomodoro
                              ? GroveTheme.pomoGrey
                              : sectionTheme.colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                        selectedIcon: MorphDockIcon(
                          outlineIcon: outline,
                          filledIcon: filled,
                          selected: true,
                          animate: animate,
                          accentColor: itemAccent,
                          secondaryColor: secondaryGradient,
                        ),
                        label: Text(label),
                      );
                    }),
                  ),
                  VerticalDivider(
                    width: 1,
                    color: isPomodoro
                        ? GroveTheme.pomoBorder
                        : sectionTheme.dividerColor,
                  ),
                  Expanded(child: bodyContent),
                ],
              )
            : bodyContent,
        bottomNavigationBar: useRail
            ? null
            : QuietGramGradientDock(
                selectedIndex: _index,
                items: dockItems,
                accentColor: isPomodoro ? GroveTheme.pomoWhite : accent,
                secondaryColor: secondaryGradient,
                surfaceColor: isPomodoro
                    ? GroveTheme.pomoCardDark
                    : sectionTheme.colorScheme.surface,
                borderColor: isPomodoro
                    ? GroveTheme.pomoBorder
                    : sectionTheme.dividerColor,
                mutedColor: isPomodoro
                    ? GroveTheme.pomoGrey
                    : sectionTheme.colorScheme.onSurface.withValues(alpha: 0.58),
                animate: animate,
                onSelected: _selectTab,
              ),
      ),
    );
  }
}
