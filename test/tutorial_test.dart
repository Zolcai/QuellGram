import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove_app/features/tutorial/quiet_gram_tutorial.dart';
import 'test_helpers.dart';

void main() {
  testWidgets(
    'Tutorial steps through all 8 unique screens, cycles interactive status demo, and completes cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = (await tester.runAsync(createTestAppState))!;
      addTearDown(() async => state.db.close());

      bool completed = false;
      await tester.pumpWidget(
        wrapWithApp(
          state,
          QuietGramTutorialScreen(onComplete: () => completed = true),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      // Step 1: Welcome
      expect(find.text('1 / 8'), findsOneWidget);
      expect(find.text('Welcome to Quiet Gram'), findsOneWidget);

      // Step 2: Interactive status marks demo
      await tester.tap(find.byKey(const Key('tutorial_next_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('2 / 8'), findsOneWidget);
      expect(find.text('Status Marks & Tap Cycle'), findsOneWidget);
      expect(find.text('Empty — tap to try'), findsOneWidget);

      await tester.tap(find.byKey(const Key('tutorial_status_demo_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('1 / 4 · Done'), findsOneWidget);

      await tester.tap(find.byKey(const Key('tutorial_status_demo_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('2 / 4 · Cancel / Not done'), findsOneWidget);

      await tester.tap(find.byKey(const Key('tutorial_status_demo_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('3 / 4 · Skip today'), findsOneWidget);

      await tester.tap(find.byKey(const Key('tutorial_status_demo_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('4 / 4 · Repeat next day'), findsOneWidget);

      // Step 3 -> 8
      final titles = [
        'Daily To-Do List',
        'Monthly Tracker',
        'Notes & Privacy',
        'Pomodoro & Progress',
        'Customize, PIN & Backup',
        'Link a Device (Local Wi-Fi)',
      ];
      for (int i = 0; i < titles.length; i++) {
        await tester.tap(find.byKey(const Key('tutorial_next_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('${i + 3} / 8'), findsOneWidget);
        expect(find.text(titles[i]), findsOneWidget);
      }

      expect(find.text('Get started'), findsOneWidget);
      await tester.tap(find.byKey(const Key('tutorial_next_btn')));
      await tester.pump();
      expect(completed, isTrue);
    },
  );

  testWidgets(
    'Tutorial renders cleanly in landscape with animations off and persists seen flag',
    (tester) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = (await tester.runAsync(() async {
        final s = await createTestAppState();
        await s.setAnimationsEnabled(false);
        return s;
      }))!;
      addTearDown(() async => state.db.close());

      expect(state.hasSeenTutorial, isFalse);

      await tester.pumpWidget(
        wrapWithApp(
          state,
          QuietGramTutorialScreen(onComplete: state.markTutorialSeen),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Welcome to Quiet Gram'), findsOneWidget);
      await tester.tap(find.byKey(const Key('tutorial_skip_btn')));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      expect(state.hasSeenTutorial, isTrue);

      // Re-loading prefs keeps hasSeenTutorial true (never repeats automatically).
      expect(state.prefs.getBool('qg_has_seen_tutorial'), isTrue);
    },
  );
}
