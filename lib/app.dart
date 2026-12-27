import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/state/app_state.dart';
import 'core/theme/grove_theme.dart';
import 'core/widgets/adaptive_shell.dart';
import 'core/widgets/motion_helpers.dart';
import 'features/splash/quiet_gram_splash.dart';
import 'features/tutorial/quiet_gram_tutorial.dart';

class GroveApp extends StatefulWidget {
  const GroveApp({super.key, required this.appState});

  final AppState appState;

  @override
  State<GroveApp> createState() => _GroveAppState();
}

class _GroveAppState extends State<GroveApp> {
  bool _splashDone = false;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>.value(
      value: widget.appState,
      child: Consumer<AppState>(
        builder: (context, state, _) {
          return MaterialApp(
            title: 'Quiet Gram',
            debugShowCheckedModeBanner: false,
            theme: GroveTheme.buildTheme(
              isDark: false,
              seedAccent: state.todoColor,
            ),
            darkTheme: GroveTheme.buildTheme(
              isDark: true,
              seedAccent: state.todoColor,
            ),
            themeMode: state.isDarkMode ? ThemeMode.dark : ThemeMode.light,
            home: Builder(
              builder: (ctx) {
                final animate = effectiveAnimationsEnabled(ctx, state);
                final child = !_splashDone
                    ? QuietGramSplash(
                        key: const ValueKey('splash'),
                        animate: animate,
                        onFinished: () => setState(() => _splashDone = true),
                      )
                    : (!state.hasSeenTutorial
                        ? QuietGramTutorialScreen(
                            key: const ValueKey('tutorial'),
                            onComplete: state.markTutorialSeen,
                          )
                        : const AdaptiveShell(key: ValueKey('shell')));
                if (!animate) return child;
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 420),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: child,
                );
              },
            ),
          );
        },
      ),
    );
  }
}
