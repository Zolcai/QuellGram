import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove_app/core/widgets/notification_permission_dialog.dart';
import 'package:grove_app/features/link/link_device_screen.dart';
import 'package:grove_app/features/link/link_service.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'test_helpers.dart';

void main() {
  group('LinkService payload & parsing', () {
    test('creates ephemeral 256-bit session with fragment-only web QR key', () {
      final now = DateTime(2027, 1, 1, 12, 0, 0);
      final s = LinkService.createEphemeralSession(
        now: now,
        lanBaseUrl: 'http://192.168.1.24:48210',
      );

      expect(s.code, matches(RegExp(r'^QG-[A-Z0-9]{4}-[A-Z0-9]{4}$')));
      expect(s.keyHex, matches(RegExp(r'^[a-f0-9]{64}$')));
      expect(s.expiresAt.difference(s.createdAt), const Duration(minutes: 2));

      final webUri = Uri.parse(s.webQrPayload);
      expect(webUri.scheme, 'https');
      expect(webUri.queryParameters.containsKey('key'), isFalse);
      expect(webUri.fragment, contains('pair=1'));
      expect(webUri.fragment, contains('key=${s.keyHex}'));

      final nativeUri = Uri.parse(s.nativeUri);
      expect(nativeUri.scheme, 'quellgram');
      expect(nativeUri.host, 'pair');
      expect(nativeUri.queryParameters['code'], s.code);

      expect(s.lanQrPayload, startsWith('http://192.168.1.24:48210/#pair=1'));
    });

    test('parses web fragment, native URI, and LAN link; rejects invalid input',
        () {
      final s = LinkService.createEphemeralSession(
        lanBaseUrl: 'http://192.168.0.15:50000',
      );

      final fromWeb = LinkService.parsePairingInput(s.webQrPayload);
      expect(fromWeb, isNotNull);
      expect(fromWeb!.code, s.code);
      expect(fromWeb.keyHex, s.keyHex);
      expect(fromWeb.origin, 'https://zolcai.github.io');

      final fromNative = LinkService.parsePairingInput(s.nativeUri);
      expect(fromNative, isNotNull);
      expect(fromNative!.code, s.code);
      expect(fromNative.keyHex, s.keyHex);

      final fromLan = LinkService.parsePairingInput(s.lanQrPayload!);
      expect(fromLan, isNotNull);
      expect(fromLan!.origin, 'http://192.168.0.15:50000');

      expect(LinkService.parsePairingInput('not a link'), isNull);
      expect(
        LinkService.parsePairingInput(
          'https://example.com/#code=BAD&key=1234',
        ),
        isNull,
      );
    });
  });

  group('LinkDeviceScreen consent gate & QR lifecycle', () {
    testWidgets('shows consent gate with no QR until confirmed, then revokes',
        (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = (await tester.runAsync(createTestAppState))!;
      addTearDown(() async => state.db.close());
      await state.setAnimationsEnabled(false);

      await tester.pumpWidget(
        wrapWithApp(state, const LinkDeviceScreen()),
      );
      await tester.pumpAndSettle();

      // Explicit consent prompt visible and NO QR rendered before confirming.
      expect(
        find.text(
          'Do you want to generate the barcode to connect to this device?',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('link_scan_qr_btn')), findsOneWidget);
      expect(find.text('Scan barcode / QR'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);

      // Confirm barcode generation inside realAsync so HttpServer binds cleanly.
      final confirmBtn = find.byKey(const Key('link_confirm_generate_btn'));
      await tester.ensureVisible(confirmBtn);
      await tester.tap(confirmBtn);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('PAIRING CODE'), findsOneWidget);
      expect(find.text('Revoke'), findsOneWidget);

      // Revoke immediately clears barcode and returns to gate.
      final revokeBtn = find.text('Revoke');
      await tester.ensureVisible(revokeBtn);
      await tester.tap(revokeBtn);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsNothing);
      expect(
        find.text(
          'Do you want to generate the barcode to connect to this device?',
        ),
        findsOneWidget,
      );
    });
  });

  group('Two-way conflict-free merge & live auto-sync', () {
    test('mergeTables pushes populated Mobile into empty Laptop without wiping and preserves hidden notes', () {
      final emptyLaptop = <String, dynamic>{
        'habits': <Map<String, dynamic>>[],
        'entry_marks': <Map<String, dynamic>>[],
        'tracker_meta': <Map<String, dynamic>>[],
        'note_categories': <Map<String, dynamic>>[],
        'notes': <Map<String, dynamic>>[
          {
            'id': 'n_hidden_laptop',
            'title': 'Secret',
            'is_hidden': 1,
            'updated_at': 100,
          },
        ],
        'pomodoro_tags': <Map<String, dynamic>>[],
        'pomodoro_sessions': <Map<String, dynamic>>[],
      };

      final mobile = <String, dynamic>{
        'habits': [
          {'id': 'h1', 'name': 'Morning Run', 'created_at': 10},
        ],
        'entry_marks': [
          {
            'habit_id': 'h1',
            'date_key': '2027-01-01',
            'slot': 0,
            'status': 'done',
            'updated_at': 200,
          },
        ],
        'tracker_meta': <Map<String, dynamic>>[],
        'note_categories': <Map<String, dynamic>>[],
        'notes': [
          {
            'id': 'n_mobile',
            'title': 'My Real Note',
            'is_hidden': 0,
            'updated_at': 300,
          },
          {
            'id': 'n_hidden_mobile',
            'title': 'Do not sync',
            'is_hidden': 1,
            'updated_at': 300,
          },
        ],
        'pomodoro_tags': <Map<String, dynamic>>[],
        'pomodoro_sessions': [
          {'id': 'p1', 'tag_name': 'Focus', 'duration_seconds': 1500},
        ],
      };

      final merged = LinkService.mergeTables(emptyLaptop, mobile);
      expect((merged['habits'] as List).length, 1);
      expect((merged['entry_marks'] as List).length, 1);
      expect((merged['pomodoro_sessions'] as List).length, 1);

      final notes = (merged['notes'] as List).cast<Map<String, dynamic>>();
      expect(notes.any((n) => n['id'] == 'n_mobile'), isTrue);
      expect(notes.any((n) => n['id'] == 'n_hidden_laptop'), isTrue);
      expect(notes.any((n) => n['id'] == 'n_hidden_mobile'), isFalse);

      // Newer updated_at wins on simultaneous ticks
      final laptopNewer = <String, dynamic>{
        ...merged,
        'entry_marks': [
          {
            'habit_id': 'h1',
            'date_key': '2027-01-01',
            'slot': 0,
            'status': 'notDone',
            'updated_at': 500,
          },
        ],
      };
      final merged2 = LinkService.mergeTables(mobile, laptopNewer);
      final mark = (merged2['entry_marks'] as List).first as Map<String, dynamic>;
      expect(mark['status'], 'notDone');
    });

    testWidgets("ask-once alarm dialog persists Don't ask me again preference",
        (tester) async {
      final state = (await tester.runAsync(createTestAppState))!;
      addTearDown(() async => state.db.close());

      await tester.pumpWidget(
        wrapWithApp(
          state,
          NotificationPermissionDialog(prefs: state.prefs),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text("Don't ask me again"), findsOneWidget);
      expect(find.byKey(const Key('alarm_dont_ask_checkbox')), findsOneWidget);

      await tester.tap(find.byKey(const Key('alarm_not_now_btn')));
      await tester.pumpAndSettle();

      expect(state.prefs.getBool(kAlarmPermAskedKey), isTrue);
      expect(state.prefs.getBool(kAlarmPermDontAskKey), isTrue);
    });
  });
}
