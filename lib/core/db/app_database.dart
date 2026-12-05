import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../sync_id.dart';

part 'app_database.g.dart';

/// A voice note. Soft-deleted (deletedAt) so restore/sync can reconcile later.
class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get audioPath => text().nullable()();
  TextColumn get transcript => text().withDefault(const Constant(''))();
  TextColumn get summary => text().withDefault(const Constant(''))();
  // One task per line.
  TextColumn get tasks => text().withDefault(const Constant(''))();
  // Stable identity across devices/backups (see newSyncId).
  TextColumn get syncId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

/// One transcription attempt, kept so on-device speed can be measured on real
/// phones (real-time factor = elapsed / audio duration).
class TranscriptionRuns extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get noteId => integer().references(Notes, #id)();
  TextColumn get model => text()();
  IntColumn get audioMs => integer()();
  IntColumn get elapsedMs => integer()();
  DateTimeColumn get createdAt => dateTime()();
}

/// One summarization attempt, for on-device speed and size measurements.
class SummaryRuns extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get noteId => integer().references(Notes, #id)();
  TextColumn get model => text()();
  IntColumn get inputChars => integer()();
  IntColumn get outputChars => integer()();
  IntColumn get elapsedMs => integer()();
  DateTimeColumn get createdAt => dateTime()();
}

/// Device preferences as key and value text (theme, summary model, language).
/// Never exported in backups: they belong to this phone (D-012).
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(tables: [Notes, TranscriptionRuns, SummaryRuns, AppSettings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// In-memory database for tests.
  AppDatabase.inMemory() : super(NativeDatabase.memory(setup: _configure));

  /// Database in a given file (used by tests; the app uses
  /// [openAppDatabase]).
  AppDatabase.file(File file) : super(NativeDatabase(file, setup: _configure));

  @override
  int get schemaVersion => 4;

  // v2: Notes.tasks + SummaryRuns. v3: Notes.syncId (backfilled) + full-text
  // search index. v4: AppSettings table (additive). Installed phones already
  // hold older databases, so upgrade in place instead of dropping data.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createSyncIndex();
      await _createSearchIndex();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(notes, notes.tasks);
        await m.createTable(summaryRuns);
      }
      if (from < 3) {
        await m.addColumn(notes, notes.syncId);
        final rows = await customSelect('SELECT id FROM notes').get();
        for (final r in rows) {
          await customStatement('UPDATE notes SET sync_id = ? WHERE id = ?', [
            newSyncId(),
            r.read<int>('id'),
          ]);
        }
        await _createSyncIndex();
        await _createSearchIndex();
      }
      if (from < 4) {
        await m.createTable(appSettings);
      }
    },
  );

  Future<void> _createSyncIndex() => customStatement(
    'CREATE UNIQUE INDEX IF NOT EXISTS notes_sync_id_idx '
    'ON notes(sync_id)',
  );

  /// External-content FTS5 index over the text columns, kept in sync by
  /// triggers. unicode61 tokenizes Urdu script as well as Latin text.
  Future<void> _createSearchIndex() async {
    const cols = 'title, transcript, summary, tasks';
    await customStatement(
      'CREATE VIRTUAL TABLE IF NOT EXISTS notes_fts USING fts5('
      "$cols, content='notes', content_rowid='id', tokenize='unicode61')",
    );
    await customStatement(
      'CREATE TRIGGER IF NOT EXISTS notes_fts_ai AFTER INSERT ON notes BEGIN '
      'INSERT INTO notes_fts(rowid, $cols) VALUES '
      '(new.id, new.title, new.transcript, new.summary, new.tasks); END',
    );
    await customStatement(
      'CREATE TRIGGER IF NOT EXISTS notes_fts_ad AFTER DELETE ON notes BEGIN '
      'INSERT INTO notes_fts(notes_fts, rowid, $cols) VALUES '
      "('delete', old.id, old.title, old.transcript, old.summary, old.tasks); "
      'END',
    );
    await customStatement(
      'CREATE TRIGGER IF NOT EXISTS notes_fts_au AFTER UPDATE ON notes BEGIN '
      'INSERT INTO notes_fts(notes_fts, rowid, $cols) VALUES '
      "('delete', old.id, old.title, old.transcript, old.summary, old.tasks); "
      'INSERT INTO notes_fts(rowid, $cols) VALUES '
      '(new.id, new.title, new.transcript, new.summary, new.tasks); END',
    );
    await customStatement("INSERT INTO notes_fts(notes_fts) VALUES('rebuild')");
  }
}

/// Runs on every connection when it opens, before migrations.
///
/// `secure_delete` makes SQLite overwrite deleted content (including FTS index
/// pages) with zeros instead of leaving it in free pages, so erased note text
/// cannot be read back from the file (QA-004). It is a per-connection setting
/// that changes no stored format, so migrations and FTS are unaffected.
void _configure(sqlite.Database db) => db.execute('PRAGMA secure_delete = ON');

LazyDatabase openAppDatabase() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    return NativeDatabase.createInBackground(
      File(p.join(dir.path, 'voice_notes.sqlite')),
      setup: _configure,
    );
  });
}
