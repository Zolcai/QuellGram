import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove_app/core/data/models.dart';
import 'package:grove_app/core/services/backup_service.dart';
import 'package:grove_app/features/progress/progress_screen.dart';
import 'test_helpers.dart';

void main() {
  testWidgets(
    'S5 Progress shows quote, 3-dot menu (theme + Hidden Notes PIN gate), focus time, and charts',
    (tester) async {
      final state = (await tester.runAsync(() async {
        final s = await createTestAppState();
        await s.security.setupPin('2468');
        await s.addHabit(
          name: 'Stretch',
          type: ItemType.habit,
          schedule: const RepeatSchedule(kind: RepeatKind.daily),
          colorValue: 0xFF7CA982,
          iconKey: 'yoga',
        );
        await s.recordPomodoroSession(
          PomodoroSession(
            id: 'ps1',
            mode: TimerMode.pomodoro,
            tagName: 'Focus',
            durationSeconds: 3000, // 50m
            startedAt: DateTime.now().subtract(const Duration(minutes: 50)),
            endedAt: DateTime.now(),
          ),
        );
        return s;
      }))!;
      addTearDown(() async => state.db.close());

      await tester.pumpWidget(wrapWithApp(state, const ProgressScreen()));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Monthly Progress'), findsOneWidget);
      expect(find.text('"Rise from the ashes like a Phoenix."'), findsOneWidget);
      expect(find.byKey(const Key('progress_phoenix_stage')), findsOneWidget);
      expect(find.text('50m'), findsOneWidget);
      expect(find.text('Daily completion'), findsOneWidget);
      expect(find.text('Monthly trend'), findsOneWidget);

      // Open 3-dot menu beside the quote -> verify all 3 items + toggle Animation Off.
      await tester.tap(find.byKey(const Key('progress_more_menu')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Light theme'), findsOneWidget);
      expect(find.text('Animation: On'), findsOneWidget);
      expect(find.text('Hidden Notes'), findsOneWidget);
      await tester.tap(find.text('Animation: On'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(state.animationsEnabled, isFalse);

      // Toggle Light theme.
      await tester.tap(find.byKey(const Key('progress_more_menu')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Light theme'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(state.isDarkMode, isFalse);

      // Open Hidden Notes -> must open PIN lock screen with sleeping Phoenix!
      await tester.tap(find.byKey(const Key('progress_more_menu')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Hidden Notes'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Hidden Notes'), findsOneWidget);
      expect(find.byKey(const Key('hidden_sleeping_phoenix')), findsOneWidget);
      expect(state.security.isHiddenAreaUnlocked, isFalse);
    },
  );

  test('Encrypted backup export and restore round-trips all data offline', () async {
    final s1 = await createTestAppState();
    final s2 = await createTestAppState();
    addTearDown(() async {
      await s1.db.close();
      await s2.db.close();
    });

    await s1.addHabit(
      name: 'Journal',
      type: ItemType.habit,
      schedule: const RepeatSchedule(kind: RepeatKind.daily),
      colorValue: 0xFF1F3D2B,
      iconKey: 'notebookOutline',
    );
    await s1.setProgressQuote('Steady beats fast');

    final svc1 = BackupService(database: s1.db, crypto: s1.crypto);
    final archive = await svc1.createEncryptedArchive(
      passphrase: 'my-secret-backup-key',
      settings: s1.exportSettingsMap(),
      pinRecordJson: s1.security.rawPinRecordJson,
    );

    final svc2 = BackupService(database: s2.db, crypto: s2.crypto);
    final decoded = await svc2.restoreEncryptedArchive(
      rawArchive: archive,
      passphrase: 'my-secret-backup-key',
    );
    await s2.importSettingsMap(decoded['settings'] as Map<String, dynamic>?);
    await s2.reloadDatabase();

    expect(s2.habits.length, 1);
    expect(s2.habits.first.name, 'Journal');
    expect(s2.progressQuote, 'Steady beats fast');
  });
}
