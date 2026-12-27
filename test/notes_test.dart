import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove_app/features/notes/notes_screen.dart';
import 'test_helpers.dart';

void main() {
  testWidgets(
    'S3 Notes hides preview for locked notes, excludes hidden notes, keeps notes on category delete, and has no VIP badge',
    (tester) async {
      final state = (await tester.runAsync(() async {
        final s = await createTestAppState();
        await s.security.setupPin('1234');

        // Normal note in Home category.
        await s.saveNote(
          s.newDraftNote(categoryId: 'cat_home').copyWith(
            title: 'Grocery List',
            body: 'Apples and oats',
          ),
        );

        // Locked note — must store encrypted payload and blank plaintext!
        final locked = await s.saveNote(
          s.newDraftNote().copyWith(
            title: 'Bank PIN',
            body: 'Super secret body',
            isLocked: true,
          ),
        );
        expect(locked.encryptedPayload, isNotNull);
        expect(locked.toMap()['title'], '');
        expect(locked.toMap()['body'], '');

        // Hidden note — must never show in normal list or search!
        await s.saveNote(
          s.newDraftNote().copyWith(
            title: 'Private Journal',
            body: 'Hidden entry',
            isHidden: true,
          ),
        );

        // Delete Home category -> Grocery List must survive as Uncategorized!
        await s.deleteCategory('cat_home');
        return s;
      }))!;
      addTearDown(() async => state.db.close());

      await tester.pumpWidget(wrapWithApp(state, const NotesScreen()));
      await tester.pumpAndSettle();

      // Category chips & NO VIP badge
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Work'), findsOneWidget);
      expect(find.text('VIP'), findsNothing);

      // Surviving note from deleted category is visible!
      expect(find.textContaining('Grocery List'), findsOneWidget);

      // Locked note shows no secret preview!
      expect(find.text('Locked note'), findsOneWidget);
      expect(find.textContaining('Bank PIN'), findsNothing);
      expect(find.textContaining('Super secret body'), findsNothing);

      // Hidden note never appears in normal list!
      expect(find.textContaining('Private Journal'), findsNothing);

      // Search for hidden note -> still never appears!
      await tester.tap(find.byIcon(Icons.search_rounded));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Private');
      await tester.pumpAndSettle();
      expect(find.textContaining('Private Journal'), findsNothing);
      expect(find.text('No matching notes'), findsOneWidget);
    },
  );
}
