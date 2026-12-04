import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/transcription/benchmarks_page.dart';

void main() {
  group('realTimeFactor', () {
    test('is engine time divided by audio length', () {
      expect(realTimeFactor(audioMs: 10000, elapsedMs: 2500), 0.25);
    });

    test('above 1.0 means slower than real time', () {
      expect(
        realTimeFactor(audioMs: 4000, elapsedMs: 4480),
        closeTo(1.12, 1e-9),
      );
    });

    test('is not a number when there is no audio', () {
      expect(realTimeFactor(audioMs: 0, elapsedMs: 100).isNaN, isTrue);
    });
  });

  group('BenchmarksPage', () {
    late AppDatabase db;

    setUp(() => db = AppDatabase.inMemory());
    tearDown(() => db.close());

    /// Removes the page and lets Drift's stream-cleanup timers fire, otherwise
    /// the test ends with a pending timer.
    Future<void> unmount(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    }

    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: const MaterialApp(home: BenchmarksPage()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows a hint when nothing has run yet', (tester) async {
      await pump(tester);
      expect(find.text('No runs yet. Record a note first.'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('lists transcription and summary runs', (tester) async {
      final repo = NotesRepository(db);
      final id = await tester.runAsync(() => repo.create(title: 'n')) as int;
      await tester.runAsync(() async {
        await repo.addRun(
          noteId: id,
          model: 'tiny',
          audio: const Duration(seconds: 10),
          elapsed: const Duration(milliseconds: 2500),
        );
        await repo.addSummaryRun(
          noteId: id,
          model: 'qwen2.5-1.5b',
          inputChars: 235,
          outputChars: 281,
          elapsed: const Duration(milliseconds: 10300),
        );
      });
      await pump(tester);

      expect(find.text('tiny: RTF 0.25'), findsOneWidget);
      expect(find.text('transcribe: audio 10.0s, took 2.5s'), findsOneWidget);
      expect(find.text('qwen2.5-1.5b: 10.3s'), findsOneWidget);
      expect(
        find.text('summarize: 235 chars in, 281 chars out'),
        findsOneWidget,
      );
      await unmount(tester);
    });
  });
}
