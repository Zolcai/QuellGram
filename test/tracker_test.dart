import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove_app/core/data/models.dart';
import 'package:grove_app/features/tracker/tracker_screen.dart';
import 'test_helpers.dart';

void main() {
  testWidgets(
    'S2 Tracker shows Habits only (excludes Tasks), landscape report, and syncs marks',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final (state, habit) = (await tester.runAsync(() async {
        final s = await createTestAppState();
        final h = await s.addHabit(
          name: 'Hydrate',
          type: ItemType.habit,
          schedule: const RepeatSchedule(kind: RepeatKind.daily),
          colorValue: 0xFF4CA6A8,
          iconKey: 'waterOutline',
        );
        await s.addHabit(
          name: 'Buy Milk',
          type: ItemType.task,
          schedule: const RepeatSchedule(kind: RepeatKind.daily),
          colorValue: 0xFFD97757,
          iconKey: 'cartOutline',
        );
        await s.setMarkStatus(
          habitId: h.id,
          dateKey: formatDateKey(DateTime.now()),
          slot: 0,
          status: EntryStatus.done,
        );
        return (s, h);
      }))!;
      addTearDown(() async => state.db.close());

      await tester.pumpWidget(wrapWithApp(state, const TrackerScreen()));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('MONTHLY HABIT TRACKER'), findsOneWidget);
      expect(find.text('Hydrate'), findsOneWidget);
      // Tasks MUST NOT appear in Monthly Tracker!
      expect(find.text('Buy Milk'), findsNothing);
      expect(find.text("Don't skip 2 days in a row"), findsOneWidget);
      expect(find.text('Result'), findsOneWidget);
      for (final code in const ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU']) {
        expect(find.text(code), findsWidgets);
      }
      expect(
        state.indexedMarks['${habit.id}|${formatDateKey(DateTime.now())}|0']
            ?.status,
        EntryStatus.done,
      );
    },
  );

  testWidgets(
    'S2 Tracker renders cleanly in portrait mode (390x844) with zero overflow and auto-syncs marks',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final (state, habit) = (await tester.runAsync(() async {
        final s = await createTestAppState();
        final h = await s.addHabit(
          name: 'Morning Run',
          type: ItemType.habit,
          schedule: const RepeatSchedule(kind: RepeatKind.daily),
          colorValue: 0xFF4F8A68,
          iconKey: 'run',
        );
        // Simulate ticking in To-Do for today -> must auto-show in Tracker!
        await s.setMarkStatus(
          habitId: h.id,
          dateKey: formatDateKey(DateTime.now()),
          slot: 0,
          status: EntryStatus.skipped,
        );
        return (s, h);
      }))!;
      addTearDown(() async => state.db.close());

      await tester.pumpWidget(wrapWithApp(state, const TrackerScreen()));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Morning Run'), findsOneWidget);
      expect(find.text('Auto-synced with To-Do'), findsOneWidget);
      expect(find.text('Swipe dates →'), findsOneWidget);
      expect(
        state.visualStatusFor(
          habit.id,
          formatDateKey(DateTime.now()),
          0,
          EntryStatus.unmarked,
        ),
        EntryStatus.skipped,
      );
    },
  );
}
