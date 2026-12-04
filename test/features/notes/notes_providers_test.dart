import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase.inMemory();
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  /// Reads the latest value the way a screen would: with a live listener, so
  /// the provider is not disposed before the database emits.
  Future<T> latest<T>(StreamProvider<T> provider) {
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);
    return container.read(provider.future);
  }

  Future<int> addNote(String title, String transcript) async {
    final repo = container.read(notesRepositoryProvider);
    final id = await repo.create(title: title);
    await repo.updateTranscript(id, transcript);
    return id;
  }

  group('search state', () {
    test('search starts closed with an empty query', () {
      expect(container.read(searchOpenProvider), isFalse);
      expect(container.read(searchQueryProvider), '');
    });

    test('opening and closing search updates the state', () {
      container.read(searchOpenProvider.notifier).set(true);
      expect(container.read(searchOpenProvider), isTrue);
      container.read(searchOpenProvider.notifier).set(false);
      expect(container.read(searchOpenProvider), isFalse);
    });

    test('typing updates the query', () {
      container.read(searchQueryProvider.notifier).set('milk');
      expect(container.read(searchQueryProvider), 'milk');
    });
  });

  group('notesProvider', () {
    test('lists every note when the query is empty', () async {
      await addNote('One', 'buy milk');
      await addNote('Two', 'call the dentist');
      final notes = await latest(notesProvider);
      expect(notes.map((n) => n.title).toSet(), {'One', 'Two'});
    });

    test('follows the search query', () async {
      await addNote('One', 'buy milk');
      await addNote('Two', 'call the dentist');

      container.read(searchQueryProvider.notifier).set('dentist');
      final hits = await latest(notesProvider);
      expect(hits.map((n) => n.title), ['Two']);

      container.read(searchQueryProvider.notifier).set('');
      final all = await latest(notesProvider);
      expect(all, hasLength(2));
    });

    test('a query with no matches gives an empty list', () async {
      await addNote('One', 'buy milk');
      container.read(searchQueryProvider.notifier).set('passport');
      expect(await latest(notesProvider), isEmpty);
    });
  });

  group('single note and run streams', () {
    test('noteProvider watches one note by id', () async {
      final id = await addNote('Solo', 'hello there');
      final note = await latest(noteProvider(id));
      expect(note?.title, 'Solo');
      expect(note?.transcript, 'hello there');
    });

    test('noteProvider gives null for an unknown id', () async {
      expect(await latest(noteProvider(999)), isNull);
    });

    test('runsProvider lists transcription runs', () async {
      final id = await addNote('Run', 'text');
      await container
          .read(notesRepositoryProvider)
          .addRun(
            noteId: id,
            model: 'tiny',
            audio: const Duration(seconds: 10),
            elapsed: const Duration(seconds: 2),
          );
      final runs = await latest(runsProvider);
      expect(runs.single.model, 'tiny');
      expect(runs.single.audioMs, 10000);
    });

    test('summaryRunsProvider lists summary runs', () async {
      final id = await addNote('Sum', 'text');
      await container
          .read(notesRepositoryProvider)
          .addSummaryRun(
            noteId: id,
            model: 'qwen2.5-1.5b',
            inputChars: 200,
            outputChars: 90,
            elapsed: const Duration(seconds: 10),
          );
      final runs = await latest(summaryRunsProvider);
      expect(runs.single.model, 'qwen2.5-1.5b');
      expect(runs.single.inputChars, 200);
    });
  });
}
