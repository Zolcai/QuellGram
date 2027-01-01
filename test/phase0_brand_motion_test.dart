import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove_app/core/brand/grove_logo.dart';
import 'package:grove_app/core/brand/phoenix_mascot.dart';
import 'package:grove_app/core/data/models.dart';
import 'package:grove_app/core/data/status_engine.dart';
import 'package:grove_app/features/splash/quiet_gram_splash.dart';
import 'test_helpers.dart';

void main() {
  test('Phoenix growth stages map accurately to monthly completion %', () {
    expect(phoenixStageForCompletion(0.0), PhoenixPose.ashes);
    expect(phoenixStageForCompletion(0.24), PhoenixPose.ashes);
    expect(phoenixStageForCompletion(0.25), PhoenixPose.egg);
    expect(phoenixStageForCompletion(0.49), PhoenixPose.egg);
    expect(phoenixStageForCompletion(0.50), PhoenixPose.chick);
    expect(phoenixStageForCompletion(0.79), PhoenixPose.chick);
    expect(phoenixStageForCompletion(0.80), PhoenixPose.full);
    expect(phoenixStageForCompletion(1.0), PhoenixPose.full);
  });

  testWidgets('QuietGramSplash renders 3s sequence and skips immediately on tap', (tester) async {
    bool finished = false;
    await tester.pumpWidget(
      MaterialApp(
        home: QuietGramSplash(onFinished: () => finished = true),
      ),
    );
    // Start (dark green + waiting clouds), mid-flight (1.0s), cloud part & logo reveal (2.1s)
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.byType(ArticulatedPhoenix), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.byType(QuietGramLogo), findsOneWidget);

    await tester.tap(find.byType(QuietGramSplash));
    await tester.pump();
    expect(finished, isTrue);
  });

  testWidgets('QuietGramSplash shows still logo and QUELLGRAM when animate is false', (tester) async {
    bool finished = false;
    await tester.pumpWidget(
      MaterialApp(
        home: QuietGramSplash(
          animate: false,
          onFinished: () => finished = true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(QuietGramLogo), findsOneWidget);
    expect(find.text('QUELLGRAM'), findsAtLeastNWidgets(1));
    expect(find.text('Productivity to the Next Level'), findsOneWidget);
    expect(find.byType(ArticulatedPhoenix), findsNothing);
    await tester.tap(find.byType(QuietGramSplash));
    await tester.pump(const Duration(milliseconds: 700));
    expect(finished, isTrue);
  });

  testWidgets('QuietGramLogo renders cleanly', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: QuietGramLogo(size: 80))),
      ),
    );
    expect(find.byType(QuietGramLogo), findsOneWidget);
  });

  test('Blue-dot postpone applies only when left selected, not while tapping through', () async {
    final state = await createTestAppState();
    addTearDown(state.db.close);

    final h = await state.addHabit(
      name: 'Stretch',
      type: ItemType.habit,
      schedule: const RepeatSchedule(kind: RepeatKind.daily),
      colorValue: 0xFF4F8A68,
      iconKey: 'yoga',
    );
    const dayKey = '2026-12-25';
    final nextDay = DateTime(2026, 12, 26);

    // Cycle: empty -> done -> notDone -> skipped -> postponed -> empty rapidly!
    for (int i = 0; i < 4; i++) {
      await state.cycleMarkStatus(
        habitId: h.id,
        dateKey: dayKey,
        slot: 0,
        postponeDelay: const Duration(milliseconds: 120),
      );
    }
    // Currently visually blue dot, NOT committed yet!
    expect(state.visualStatusFor(h.id, dayKey, 0, EntryStatus.unmarked), EntryStatus.postponed);
    expect(
      StatusEngine.occurrencesForHabitOnDate(h, nextDay, state.indexedMarks).length,
      1,
    );

    // Tap straight through to empty before delay expires -> never postpones!
    await state.cycleMarkStatus(
      habitId: h.id,
      dateKey: dayKey,
      slot: 0,
      postponeDelay: const Duration(milliseconds: 120),
    );
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(state.visualStatusFor(h.id, dayKey, 0, EntryStatus.unmarked), EntryStatus.unmarked);
    expect(
      StatusEngine.occurrencesForHabitOnDate(h, nextDay, state.indexedMarks).length,
      1,
    );

    // Now cycle to blue dot and LEAVE it selected -> commits carry-over to next day!
    for (int i = 0; i < 4; i++) {
      await state.cycleMarkStatus(
        habitId: h.id,
        dateKey: dayKey,
        slot: 0,
        postponeDelay: const Duration(milliseconds: 80),
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 160));
    expect(
      StatusEngine.occurrencesForHabitOnDate(h, nextDay, state.indexedMarks).length,
      2,
    );
  });
}
