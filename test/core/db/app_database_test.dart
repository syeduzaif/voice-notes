import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sql;
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';

/// Builds a database exactly as an older app version left it on a phone, so
/// the upgrade runs against real old data instead of a fresh schema.
sql.Database _oldDatabase({required int version}) {
  final raw = sql.sqlite3.openInMemory();
  raw.execute('''
CREATE TABLE notes (
  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  title TEXT NOT NULL DEFAULT '',
  audio_path TEXT NULL,
  transcript TEXT NOT NULL DEFAULT '',
  summary TEXT NOT NULL DEFAULT '',
  ${version >= 2 ? "tasks TEXT NOT NULL DEFAULT ''," : ''}
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted_at INTEGER NULL
);
CREATE TABLE transcription_runs (
  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  note_id INTEGER NOT NULL REFERENCES notes (id),
  model TEXT NOT NULL,
  audio_ms INTEGER NOT NULL,
  elapsed_ms INTEGER NOT NULL,
  created_at INTEGER NOT NULL
);
''');
  if (version >= 2) {
    raw.execute('''
CREATE TABLE summary_runs (
  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  note_id INTEGER NOT NULL REFERENCES notes (id),
  model TEXT NOT NULL,
  input_chars INTEGER NOT NULL,
  output_chars INTEGER NOT NULL,
  elapsed_ms INTEGER NOT NULL,
  created_at INTEGER NOT NULL
);
''');
  }
  const when = 1700000000;
  raw.execute(
    'INSERT INTO notes (title, transcript, summary, created_at, updated_at) '
    'VALUES (?, ?, ?, ?, ?)',
    ['Groceries', 'buy milk and eggs tomorrow', 'Shopping list', when, when],
  );
  raw.execute(
    'INSERT INTO notes (title, transcript, summary, created_at, updated_at) '
    'VALUES (?, ?, ?, ?, ?)',
    ['', 'call the dentist next week', '', when + 60, when + 60],
  );
  raw.execute(
    'INSERT INTO notes (title, transcript, summary, created_at, updated_at, '
    'deleted_at) VALUES (?, ?, ?, ?, ?, ?)',
    ['Old', 'deleted milk note', '', when + 120, when + 120, when + 180],
  );
  raw.execute('PRAGMA user_version = $version');
  return raw;
}

/// The latest search result for [query].
Future<List<Note>> searchOnce(NotesRepository repo, String query) =>
    repo.search(query).first;

void main() {
  group('upgrade from v2 (before sync ids and search)', () {
    late AppDatabase db;
    late NotesRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.opened(_oldDatabase(version: 2)));
      repo = NotesRepository(db);
    });

    tearDown(() => db.close());

    test('keeps every existing note, including soft-deleted ones', () async {
      final all = await db.select(db.notes).get();
      expect(all, hasLength(3));
      expect(
        all.map((n) => n.transcript),
        containsAll([
          'buy milk and eggs tomorrow',
          'call the dentist next week',
          'deleted milk note',
        ]),
      );
      expect(all.where((n) => n.deletedAt != null), hasLength(1));
    });

    test('gives each note its own non-empty sync id', () async {
      final ids = (await db.select(db.notes).get()).map((n) => n.syncId);
      expect(ids.every((s) => s != null && s.isNotEmpty), isTrue);
      expect(ids.toSet(), hasLength(3));
    });

    test('sync ids are unique at the database level', () async {
      final first = (await db.select(db.notes).get()).first;
      await expectLater(
        db.customStatement('UPDATE notes SET sync_id = ? WHERE id != ?', [
          first.syncId,
          first.id,
        ]),
        throwsA(anything),
      );
    });

    test('search finds migrated notes and hides deleted ones', () async {
      final hits = await searchOnce(repo, 'milk');
      expect(hits.map((n) => n.title), ['Groceries']);
      expect(
        (await searchOnce(repo, 'dentist')).single.transcript,
        contains('dentist'),
      );
    });

    test('new notes are indexed after the upgrade', () async {
      await repo.create(title: 'Fresh');
      await repo.updateTranscript(
        (await searchOnce(repo, 'Fresh')).single.id,
        'remember the passport',
      );
      expect(await searchOnce(repo, 'passport'), hasLength(1));
    });

    test('keeps the search index in step when text changes', () async {
      final milk = (await searchOnce(repo, 'milk')).single;
      await repo.updateTranscript(milk.id, 'buy bread instead');
      expect(await searchOnce(repo, 'milk'), isEmpty);
      expect(await searchOnce(repo, 'bread'), hasLength(1));
    });

    test('reopening an upgraded database keeps the same sync ids', () async {
      // A second launch must not re-run the upgrade and re-key every note.
      final raw = _oldDatabase(version: 2);
      final first = AppDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      final firstIds = {
        for (final n in await first.select(first.notes).get()) n.id: n.syncId,
      };
      await first.close();

      final second = AppDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      final secondIds = {
        for (final n in await second.select(second.notes).get()) n.id: n.syncId,
      };
      await second.close();
      raw.close();

      expect(secondIds, firstIds);
      expect(secondIds.values.toSet(), hasLength(3));
    });
  });

  group('upgrade from v1 (before tasks)', () {
    test('adds the tasks column and run table, keeping notes', () async {
      final db = AppDatabase(NativeDatabase.opened(_oldDatabase(version: 1)));
      addTearDown(db.close);

      final notes = await db.select(db.notes).get();
      expect(notes, hasLength(3));
      expect(notes.every((n) => n.tasks.isEmpty), isTrue);
      expect(notes.every((n) => n.syncId != null), isTrue);

      final repo = NotesRepository(db);
      await repo.saveSummary(notes.first.id, 'A summary', ['one', 'two']);
      expect((await repo.watchOne(notes.first.id).first)!.tasks, 'one\ntwo');
      await repo.addSummaryRun(
        noteId: notes.first.id,
        model: 'm',
        inputChars: 10,
        outputChars: 5,
        elapsed: const Duration(milliseconds: 5),
      );
      expect(await repo.watchSummaryRuns().first, hasLength(1));
    });
  });

  group('fresh install', () {
    test('creates the sync index and search index from scratch', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      final repo = NotesRepository(db);

      final a = await repo.create(title: 'alpha note');
      final b = await repo.create(title: 'beta note');
      final notes = await db.select(db.notes).get();
      expect(
        notes.map((n) => n.syncId).toSet(),
        hasLength(2),
        reason: 'create() assigns a distinct sync id',
      );
      await expectLater(
        db.customStatement('UPDATE notes SET sync_id = ? WHERE id = ?', [
          notes.firstWhere((n) => n.id == a).syncId,
          b,
        ]),
        throwsA(anything),
      );
      expect(await searchOnce(repo, 'alpha'), hasLength(1));
    });
  });
}
