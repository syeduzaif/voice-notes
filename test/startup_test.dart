import 'package:drift/drift.dart'
    show QueryRow, ResultSetImplementation, Selectable, Variable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/startup.dart';

class _BrokenDb extends Mock implements AppDatabase {
  @override
  Selectable<QueryRow> customSelect(
    String query, {
    List<Variable> variables = const [],
    Set<ResultSetImplementation<dynamic, dynamic>> readsFrom = const {},
  }) =>
      throw StateError('/data/user/0/app/databases/voice_notes.sqlite locked');
}

void main() {
  test('databaseOpens is true for a readable database', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    expect(await databaseOpens(db), isTrue);
  });

  test('databaseOpens is false (and does not throw) when it cannot open', () {
    expect(databaseOpens(_BrokenDb()), completion(isFalse));
  });

  test('loadStartupState is null when the database is unreadable', () async {
    final c = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(_BrokenDb())],
    );
    addTearDown(c.dispose);
    expect(await loadStartupState(c), isNull);
  });

  testWidgets('database error: card with Retry; Retry then opens the app', (
    tester,
  ) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    var loads = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: StartupGate(
          initial: null,
          load: () async => ++loads < 2 ? null : false,
        ),
      ),
    );
    expect(
      find.byKey(const ValueKey('error-database-open-failed')),
      findsOneWidget,
    );
    expect(find.text('Could not open your notes'), findsOneWidget);
    expect(find.textContaining('Nothing was deleted'), findsOneWidget);
    expect(find.textContaining('/data'), findsNothing);

    // Still failing: the card stays, nothing is wiped.
    await tester.tap(find.byKey(const Key('startup-retry')));
    await tester.pumpAndSettle();
    expect(loads, 1);
    expect(find.byKey(const Key('startup-retry')), findsOneWidget);

    await tester.tap(find.byKey(const Key('startup-retry')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('error-database-open-failed')),
      findsNothing,
    );
    expect(find.text('No notes yet'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  });
}
