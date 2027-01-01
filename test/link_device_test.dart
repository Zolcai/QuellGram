import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
