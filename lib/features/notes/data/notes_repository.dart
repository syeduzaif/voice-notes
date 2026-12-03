import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';

/// Local-first access to notes. All reads hide soft-deleted rows.
class NotesRepository {
  NotesRepository(this._db, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  Stream<List<Note>> watchAll() {
    final q = _db.select(_db.notes)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    return q.watch();
  }

  Future<int> create({String title = '', String? audioPath}) {
    final now = _now();
    return _db
        .into(_db.notes)
        .insert(
          NotesCompanion.insert(
            title: Value(title),
            audioPath: Value(audioPath),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> updateTranscript(int id, String transcript) {
    return (_db.update(_db.notes)..where((t) => t.id.equals(id))).write(
      NotesCompanion(transcript: Value(transcript), updatedAt: Value(_now())),
    );
  }

  Future<void> softDelete(int id) {
    final now = _now();
    return (_db.update(_db.notes)..where((t) => t.id.equals(id))).write(
      NotesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  Future<void> addRun({
    required int noteId,
    required String model,
    required Duration audio,
    required Duration elapsed,
  }) {
    return _db
        .into(_db.transcriptionRuns)
        .insert(
          TranscriptionRunsCompanion.insert(
            noteId: noteId,
            model: model,
            audioMs: audio.inMilliseconds,
            elapsedMs: elapsed.inMilliseconds,
            createdAt: _now(),
          ),
        );
  }

  Stream<List<TranscriptionRun>> watchRuns() {
    final q = _db.select(_db.transcriptionRuns)
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    return q.watch();
  }

  Stream<Note?> watchOne(int id) {
    final q = _db.select(_db.notes)..where((t) => t.id.equals(id));
    return q.watchSingleOrNull();
  }

  Future<void> saveSummary(int id, String summary, List<String> tasks) {
    return (_db.update(_db.notes)..where((t) => t.id.equals(id))).write(
      NotesCompanion(
        summary: Value(summary),
        tasks: Value(tasks.join('\n')),
        updatedAt: Value(_now()),
      ),
    );
  }

  Future<void> addSummaryRun({
    required int noteId,
    required String model,
    required int inputChars,
    required int outputChars,
    required Duration elapsed,
  }) {
    return _db
        .into(_db.summaryRuns)
        .insert(
          SummaryRunsCompanion.insert(
            noteId: noteId,
            model: model,
            inputChars: inputChars,
            outputChars: outputChars,
            elapsedMs: elapsed.inMilliseconds,
            createdAt: _now(),
          ),
        );
  }

  Stream<List<SummaryRun>> watchSummaryRuns() {
    final q = _db.select(_db.summaryRuns)
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    return q.watch();
  }
}
