import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove_app/core/data/models.dart';
import 'package:grove_app/features/pomodoro/flip_clock.dart';
import 'package:grove_app/features/pomodoro/pomodoro_controller.dart';
import 'package:grove_app/features/pomodoro/pomodoro_screen.dart';
import 'test_helpers.dart';

void main() {
  testWidgets(
    'S4 Pomodoro uses 25/5/15 defaults and renders monochrome flip clock in portrait and landscape',
    (tester) async {
      final state = (await tester.runAsync(() => createTestAppState()))!;
      addTearDown(() async => state.db.close());

      // Verify controller defaults directly.
      final ctrl = PomodoroController(appState: state, prefs: state.prefs);
      expect(ctrl.focusSeconds, 25 * 60);
      expect(ctrl.shortBreakSeconds, 5 * 60);
      expect(ctrl.longBreakSeconds, 15 * 60);
      ctrl.setMode(TimerMode.intervals);
      expect(ctrl.phaseLabel, contains('Work'));
      ctrl.dispose();

      // Portrait flip clock
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(wrapWithApp(state, const PomodoroScreen()));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Focus'), findsAtLeastNWidgets(1));
      expect(find.text('25'), findsOneWidget);
      expect(find.text('00'), findsOneWidget);
      expect(find.byKey(const Key('pomo_maximize_btn')), findsOneWidget);
      expect(find.byKey(const Key('pomo_phoenix_outline')), findsOneWidget);

      // Rotate to landscape (side-by-side flip clock + vertical buttons!)
      tester.view.physicalSize = const Size(915, 412);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('25'), findsOneWidget);
      expect(find.text('00'), findsOneWidget);
    },
  );

  testWidgets(
    'FlipClockCard performs mechanical 3D split-flap animation on every value change',
    (tester) async {
      Widget buildCard(String value, {bool animate = true}) => MaterialApp(
            home: Scaffold(
              body: Center(
                child: FlipClockCard(
                  value: value,
                  width: 180,
                  height: 200,
                  animate: animate,
                ),
              ),
            ),
          );

      await tester.pumpWidget(buildCard('09'));
      expect(find.text('09'), findsOneWidget);
      expect(find.byKey(const ValueKey('flip_top_flap')), findsNothing);
      expect(find.byKey(const ValueKey('flip_bottom_flap')), findsNothing);

      // Trigger flip 09 -> 08
      await tester.pumpWidget(buildCard('08'));
      await tester.pump(const Duration(milliseconds: 120)); // phase 1: top flap falling
      expect(find.byKey(const ValueKey('flip_top_flap')), findsOneWidget);
      expect(find.byKey(const ValueKey('flip_bottom_flap')), findsNothing);
      expect(find.text('09'), findsWidgets);
      expect(find.text('08'), findsWidgets);

      await tester.pump(const Duration(milliseconds: 220)); // phase 2: bottom flap dropping
      expect(find.byKey(const ValueKey('flip_top_flap')), findsNothing);
      expect(find.byKey(const ValueKey('flip_bottom_flap')), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 260)); // settled cleanly
      expect(find.byKey(const ValueKey('flip_top_flap')), findsNothing);
      expect(find.byKey(const ValueKey('flip_bottom_flap')), findsNothing);
      expect(find.text('08'), findsOneWidget);

      // Animation off snaps immediately with zero flip flaps
      await tester.pumpWidget(buildCard('07', animate: false));
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.byKey(const ValueKey('flip_top_flap')), findsNothing);
      expect(find.byKey(const ValueKey('flip_bottom_flap')), findsNothing);
      expect(find.text('07'), findsOneWidget);
    },
  );
}
