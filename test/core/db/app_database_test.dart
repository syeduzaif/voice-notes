import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sql;
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';
import 'package:voice_notes_local/features/settings/data/settings_repository.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';
import 'package:voice_notes_local/features/transcription/spike_language.dart';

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
  ${version >= 3 ? 'sync_id TEXT NULL,' : ''}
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
  if (version >= 3) {
    // The v3 search index and sync-id index, as the v3 app created them.
    raw.execute('''
CREATE UNIQUE INDEX notes_sync_id_idx ON notes(sync_id);
CREATE VIRTUAL TABLE notes_fts USING fts5(
  title, transcript, summary, tasks,
  content='notes', content_rowid='id', tokenize='unicode61');
CREATE TRIGGER notes_fts_ai AFTER INSERT ON notes BEGIN
  INSERT INTO notes_fts(rowid, title, transcript, summary, tasks)
  VALUES (new.id, new.title, new.transcript, new.summary, new.tasks); END;
CREATE TRIGGER notes_fts_ad AFTER DELETE ON notes BEGIN
  INSERT INTO notes_fts(notes_fts, rowid, title, transcript, summary, tasks)
  VALUES ('delete', old.id, old.title, old.transcript, old.summary, old.tasks);
END;
CREATE TRIGGER notes_fts_au AFTER UPDATE ON notes BEGIN
  INSERT INTO notes_fts(notes_fts, rowid, title, transcript, summary, tasks)
  VALUES ('delete', old.id, old.title, old.transcript, old.summary, old.tasks);
  INSERT INTO notes_fts(rowid, title, transcript, summary, tasks)
  VALUES (new.id, new.title, new.transcript, new.summary, new.tasks); END;
''');
  }
  const when = 1700000000;
  final syncCol = version >= 3 ? ', sync_id' : '';
  final syncVal = version >= 3 ? ', ?' : '';
  void insert(List<Object?> v, {bool deleted = false, String? sync}) {
    raw.execute(
      'INSERT INTO notes (title, transcript, summary, created_at, updated_at'
      '${deleted ? ', deleted_at' : ''}$syncCol) '
      'VALUES (?, ?, ?, ?, ?${deleted ? ', ?' : ''}$syncVal)',
      [...v, if (version >= 3) sync],
    );
  }

  insert([
    'Groceries',
    'buy milk and eggs tomorrow',
    'Shopping list',
    when,
    when,
  ], sync: 'sync-groceries');
  insert([
    '',
    'call the dentist next week',
    '',
    when + 60,
    when + 60,
  ], sync: 'sync-dentist');
  insert(
    ['Old', 'deleted milk note', '', when + 120, when + 120, when + 180],
    deleted: true,
    sync: 'sync-old',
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

  group('upgrade from v3 (before settings)', () {
    late AppDatabase db;
    late NotesRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.opened(_oldDatabase(version: 3)));
      repo = NotesRepository(db);
    });

    tearDown(() => db.close());

    test('is at schema version 4', () {
      expect(db.schemaVersion, 4);
    });

    test('keeps every note and its existing sync id', () async {
      final all = await db.select(db.notes).get();
      expect(all, hasLength(3));
      expect(
        {for (final n in all) n.transcript: n.syncId},
        {
          'buy milk and eggs tomorrow': 'sync-groceries',
          'call the dentist next week': 'sync-dentist',
          'deleted milk note': 'sync-old',
        },
      );
    });

    test('keeps the search index working', () async {
      expect((await searchOnce(repo, 'milk')).map((n) => n.title), [
        'Groceries',
      ]);
      await repo.create(title: 'Fresh');
      expect(await searchOnce(repo, 'Fresh'), hasLength(1));
    });

    test('creates an empty AppSettings table that accepts values', () async {
      expect(await db.select(db.appSettings).get(), isEmpty);
      await SettingsRepository(db).setThemeMode(ThemeMode.dark);
      expect((await SettingsRepository(db).load()).themeMode, ThemeMode.dark);
    });
  });

  group('upgrade to v4 from older databases', () {
    for (final from in [1, 2]) {
      test('v$from gets AppSettings and keeps its notes', () async {
        final db = AppDatabase(
          NativeDatabase.opened(_oldDatabase(version: from)),
        );
        addTearDown(db.close);
        expect(await db.select(db.appSettings).get(), isEmpty);
        expect(await db.select(db.notes).get(), hasLength(3));
        await SettingsRepository(db).setLanguage(SpikeLanguage.english);
        expect(
          (await SettingsRepository(db).load()).language,
          SpikeLanguage.english,
        );
      });
    }

    test('reopening a v4 database does not re-run the upgrade', () async {
      final raw = _oldDatabase(version: 3);
      final first = AppDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      await SettingsRepository(first).setSummaryModel(SummaryModel.qwen05);
      final firstIds = {
        for (final n in await first.select(first.notes).get()) n.id: n.syncId,
      };
      await first.close();
      expect(raw.select('PRAGMA user_version').single.values.single, 4);

      final second = AppDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      // A re-run would fail on "table already exists" or lose the setting.
      final prefs = await SettingsRepository(second).load();
      final secondIds = {
        for (final n in await second.select(second.notes).get()) n.id: n.syncId,
      };
      await second.close();
      raw.close();

      expect(prefs.summaryModel, SummaryModel.qwen05);
      expect(secondIds, firstIds);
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

    test('creates the empty AppSettings table', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      expect(await db.select(db.appSettings).get(), isEmpty);
    });
  });
  group('secure_delete (QA-004)', () {
    test('is on for every connection the app opens', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      final row = await db.customSelect('PRAGMA secure_delete').getSingle();
      expect(row.data.values.single, 1);
    });

    test('erased note text is not left behind in the database file', () async {
      final dir = await Directory.systemTemp.createTemp('securedel');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/n.sqlite');
      final db = AppDatabase.file(file);
      final repo = NotesRepository(db);
      const secret = 'zebra-quartz-secret-passphrase-text';
      final id = await repo.create();
      await repo.updateTranscript(id, '$secret ${'x' * 3000}');
      await repo.deleteNote(id);
      await db.close();
      final bytes = await file.readAsBytes();
      expect(String.fromCharCodes(bytes).contains(secret), isFalse);
    });

    test('upgrading an old database and search work with it on', () async {
      final raw = _oldDatabase(version: 3)
        ..execute('PRAGMA secure_delete = ON');
      final db = AppDatabase(NativeDatabase.opened(raw));
      addTearDown(db.close);
      final repo = NotesRepository(db);
      expect(await db.select(db.notes).get(), hasLength(3));
      final id = await repo.create(title: 'Fresh');
      await repo.deleteNote(id);
      expect(await searchOnce(repo, 'milk'), hasLength(1));
      expect(await searchOnce(repo, 'Fresh'), isEmpty);
    });
  });
}
