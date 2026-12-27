import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove_app/core/data/models.dart';
import 'package:grove_app/core/data/status_engine.dart';
import 'package:grove_app/core/security/crypto_service.dart';
import 'package:grove_app/core/theme/color_utils.dart';

void main() {
  group('StatusEngine', () {
    final habit = HabitItem(
      id: 'h1',
      name: 'Morning Walk',
      type: ItemType.habit,
      schedule: const RepeatSchedule(kind: RepeatKind.daily),
      colorValue: 0xFF4F8A68,
      iconKey: 'walk',
      sortOrder: 0,
      createdAt: DateTime(2026, 1, 1),
    );

    test('handles exact days in month including leap years', () {
      expect(StatusEngine.daysInMonth(2024, 2), 29);
      expect(StatusEngine.daysInMonth(2026, 2), 28);
      expect(StatusEngine.daysInMonth(2000, 2), 29);
      expect(StatusEngine.daysInMonth(1900, 2), 28);
      expect(StatusEngine.daysInMonth(2026, 4), 30);
      expect(StatusEngine.daysInMonth(2026, 12), 31);
    });

    test('postpone creates carry-over entry next day, capped at 2', () {
      final marks = StatusEngine.indexMarks([
        EntryMark(
          habitId: 'h1',
          dateKey: '2026-12-25',
          slot: 0,
          status: EntryStatus.postponed,
          updatedAt: DateTime(2026, 12, 25),
        ),
        EntryMark(
          habitId: 'h1',
          dateKey: '2026-12-25',
          slot: 1,
          status: EntryStatus.postponed,
          updatedAt: DateTime(2026, 12, 25),
        ),
      ]);

      final occs = StatusEngine.occurrencesForHabitOnDate(
        habit,
        DateTime(2026, 12, 26),
        marks,
      );

      // Must appear twice on 26th (regular + postponed), never 3.
      expect(occs.length, 2);
      expect(occs[0].slot, 0);
      expect(occs[0].isCarryOver, isFalse);
      expect(occs[1].slot, 1);
      expect(occs[1].isCarryOver, isTrue);
    });

    test('carry-over and regular entries can be marked separately', () {
      final marks = StatusEngine.indexMarks([
        EntryMark(
          habitId: 'h1',
          dateKey: '2026-12-25',
          slot: 0,
          status: EntryStatus.postponed,
          updatedAt: DateTime(2026, 12, 25),
        ),
        EntryMark(
          habitId: 'h1',
          dateKey: '2026-12-26',
          slot: 0,
          status: EntryStatus.done,
          updatedAt: DateTime(2026, 12, 26),
        ),
        EntryMark(
          habitId: 'h1',
          dateKey: '2026-12-26',
          slot: 1,
          status: EntryStatus.notDone,
          updatedAt: DateTime(2026, 12, 26),
        ),
      ]);

      final occs = StatusEngine.occurrencesForHabitOnDate(
        habit,
        DateTime(2026, 12, 26),
        marks,
      );
      expect(occs[0].status, EntryStatus.done);
      expect(occs[1].status, EntryStatus.notDone);
    });

    test('completion formula excludes skipped, postponed, and future', () {
      final today = DateTime(2026, 12, 26);
      final occurrences = [
        DailyOccurrence(
          habit: habit,
          dateKey: '2026-12-22',
          slot: 0,
          status: EntryStatus.done,
          isCarryOver: false,
        ),
        DailyOccurrence(
          habit: habit,
          dateKey: '2026-12-23',
          slot: 0,
          status: EntryStatus.notDone,
          isCarryOver: false,
        ),
        DailyOccurrence(
          habit: habit,
          dateKey: '2026-12-24',
          slot: 0,
          status: EntryStatus.skipped,
          isCarryOver: false,
        ),
        DailyOccurrence(
          habit: habit,
          dateKey: '2026-12-25',
          slot: 0,
          status: EntryStatus.postponed,
          isCarryOver: false,
        ),
        DailyOccurrence(
          habit: habit,
          dateKey: '2026-12-26',
          slot: 0,
          status: EntryStatus.unmarked, // today/past unmarked -> counts!
          isCarryOver: false,
        ),
        DailyOccurrence(
          habit: habit,
          dateKey: '2026-12-27',
          slot: 0,
          status: EntryStatus.unmarked, // future -> excluded!
          isCarryOver: false,
        ),
      ];

      // done=1, counted=(done=1 + notDone=1 + unmarkedPast=1)=3 => 1/3
      final ratio = StatusEngine.completionRatio(occurrences, today: today);
      expect(ratio, closeTo(1 / 3, 0.0001));
    });
  });

  group('ColorUtils', () {
    test('picks dark text on beige and light text on dark green', () {
      const darkGreen = Color(0xFF1F3D2B);
      const beige = Color(0xFFEADFC8);

      final onGreen = ColorUtils.readableOn(darkGreen);
      final onBeige = ColorUtils.readableOn(beige);

      expect(ColorUtils.contrastRatio(darkGreen, onGreen), greaterThan(7.0));
      expect(ColorUtils.contrastRatio(beige, onBeige), greaterThan(7.0));
      expect(onGreen.computeLuminance(), greaterThan(0.7));
      expect(onBeige.computeLuminance(), lessThan(0.1));
    });
  });

  group('CryptoService', () {
    final crypto = CryptoService(pbkdf2Iterations: 5000);

    test('sets up PIN without storing plaintext and decrypts notes', () async {
      final setup = await crypto.setupPin('4829');
      expect(setup.record.encode().contains('4829'), isFalse);

      final wrong = await crypto.verifyPin('0000', setup.record);
      expect(wrong, isNull);

      final okDek = await crypto.verifyPin('4829', setup.record);
      expect(okDek, isNotNull);

      final cipher = await crypto.encryptString('Secret diary', okDek!);
      expect(cipher.contains('Secret diary'), isFalse);
      final plain = await crypto.decryptString(cipher, okDek);
      expect(plain, 'Secret diary');

      final changed = await crypto.changePin(
        oldPin: '4829',
        newPin: '9134',
        currentRecord: setup.record,
      );
      expect(changed, isNotNull);

      final newDek = await crypto.verifyPin('9134', changed!);
      expect(newDek, isNotNull);
      // Same DEK means previously encrypted notes still decrypt seamlessly.
      expect(await crypto.decryptString(cipher, newDek!), 'Secret diary');
    });

    test('encrypts and decrypts backup archive', () async {
      final sample = {
        'app': 'Grove',
        'count': 42,
        'nested': {'ok': true},
      };
      final archive = await crypto.encryptBackup(sample, 'strong-pass-123');
      expect(archive.contains('Grove'), isFalse);

      final restored = await crypto.decryptBackup(archive, 'strong-pass-123');
      expect(restored['count'], 42);
      expect((restored['nested'] as Map)['ok'], isTrue);

      await expectLater(
        () => crypto.decryptBackup(archive, 'wrong-pass'),
        throwsException,
      );
    });
  });
}
