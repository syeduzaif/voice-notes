import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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

@DriftDatabase(tables: [Notes, TranscriptionRuns, SummaryRuns])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// In-memory database for tests.
  AppDatabase.inMemory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 2;

  // v2 adds Notes.tasks and the SummaryRuns table. Installed phones already
  // hold a v1 database, so upgrade in place instead of dropping data.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(notes, notes.tasks);
        await m.createTable(summaryRuns);
      }
    },
  );
}

LazyDatabase openAppDatabase() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    return NativeDatabase.createInBackground(
      File(p.join(dir.path, 'voice_notes.sqlite')),
    );
  });
}
