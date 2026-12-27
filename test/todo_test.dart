import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove_app/core/data/models.dart';
import 'package:grove_app/features/todo/todo_screen.dart';
import 'test_helpers.dart';

void main() {
  testWidgets(
    'S1 To-Do uses tap-cycle marks, shows postponed copy, and launches Phoenix when all done',
    (tester) async {
      final (state, habit) = (await tester.runAsync(() async {
        final s = await createTestAppState();
        final h = await s.addHabit(
          name: 'Read 20 pages',
          type: ItemType.habit,
          schedule: const RepeatSchedule(kind: RepeatKind.daily),
          colorValue: 0xFF4F8A68,
          iconKey: 'bookOpenVariant',
        );
        final yesterday = DateTime.now().subtract(const Duration(days: 1));
        await s.setMarkStatus(
          habitId: h.id,
          dateKey: formatDateKey(yesterday),
          slot: 0,
          status: EntryStatus.postponed,
        );
        return (s, h);
      }))!;

      addTearDown(() async => state.db.close());

      await tester.pumpWidget(wrapWithApp(state, const TodoScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Today'), findsOneWidget);
      expect(find.text(formatDayCode(DateTime.now().weekday)), findsWidgets);
      expect(
        const RepeatSchedule(kind: RepeatKind.weekdays).summary,
        'MO–FR',
      );
      expect(
        const RepeatSchedule(
          kind: RepeatKind.weekly,
          daysOfWeek: [1, 3, 5],
        ).summary,
        'MO, WE, FR',
      );
      // Regular + postponed copy both appear today!
      expect(find.text('Read 20 pages'), findsNWidgets(2));
      expect(find.text('Postponed'), findsOneWidget);

      // Single tap cycles empty -> green tick (done).
      await tester.tap(find.byKey(Key('status_${habit.id}_0')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      expect(
        state.indexedMarks['${habit.id}|${formatDateKey(DateTime.now())}|0']
            ?.status,
        EntryStatus.done,
      );

      // Mark the postponed copy done too -> small Phoenix takes flight!
      await tester.tap(find.byKey(Key('status_${habit.id}_1')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('todo_phoenix_flight')), findsOneWidget);
    },
  );

  testWidgets(
    'S1 To-Do saves habit time, persists it, displays time badge, and sorts chronologically',
    (tester) async {
      final state = (await tester.runAsync(() async {
        final s = await createTestAppState();
        // Add untimed, then 9:00 AM, then 6:30 AM to verify sorting puts timed ascending first.
        await s.addHabit(
          name: 'Untimed journal',
          type: ItemType.habit,
          schedule: const RepeatSchedule(kind: RepeatKind.daily),
          colorValue: 0xFF6B9AC4,
          iconKey: 'notebookOutline',
        );
        final late = await s.addHabit(
          name: 'Focus block',
          type: ItemType.habit,
          schedule: const RepeatSchedule(kind: RepeatKind.daily),
          colorValue: 0xFF4F8A68,
          iconKey: 'timerOutline',
          scheduledHour: 9,
          scheduledMinute: 0,
        );
        await s.addHabit(
          name: 'Morning run',
          type: ItemType.habit,
          schedule: const RepeatSchedule(kind: RepeatKind.daily),
          colorValue: 0xFFE86A33,
          iconKey: 'run',
          scheduledHour: 6,
          scheduledMinute: 30,
        );

        // Reload from SQLite to confirm schema & column persistence round-trip.
        await s.reloadDatabase();

        // Confirm clearTime works when editing.
        final reloadedLate = s.habits.firstWhere((h) => h.id == late.id);
        expect(reloadedLate.scheduledHour, 9);
        expect(reloadedLate.scheduledMinute, 0);
        expect(reloadedLate.formattedTime, '9:00 AM');
        return s;
      }))!;

      addTearDown(() async => state.db.close());

      await tester.pumpWidget(wrapWithApp(state, const TodoScreen()));
      await tester.pumpAndSettle();

      expect(find.text('6:30 AM'), findsOneWidget);
      expect(find.text('9:00 AM'), findsOneWidget);

      final yRun = tester.getTopLeft(find.text('Morning run')).dy;
      final yFocus = tester.getTopLeft(find.text('Focus block')).dy;
      final yUntimed = tester.getTopLeft(find.text('Untimed journal')).dy;
      expect(yRun < yFocus, isTrue);
      expect(yFocus < yUntimed, isTrue);

      // Verify editor UI displays the saved time and allows clearing it.
      await tester.tap(find.text('Morning run'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('habit_time_picker_btn')), findsOneWidget);
      expect(find.byKey(const Key('habit_time_clear_btn')), findsOneWidget);
      await tester.tap(find.byKey(const Key('habit_time_clear_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Set a time'), findsOneWidget);
      final saveBtn = find.text('Save changes');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      expect(
        state.habits.firstWhere((h) => h.name == 'Morning run').hasScheduledTime,
        isFalse,
      );

      // Verify clearing time updates model & DB.
      await tester.runAsync(() async {
        final late = state.habits.firstWhere((h) => h.name == 'Focus block');
        await state.updateHabit(late.copyWith(clearTime: true));
        await state.reloadDatabase();
      });
      final cleared = state.habits.firstWhere((h) => h.name == 'Focus block');
      expect(cleared.hasScheduledTime, isFalse);
      expect(cleared.formattedTime, isNull);
    },
  );
}
