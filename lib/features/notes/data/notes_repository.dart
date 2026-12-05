import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../../../core/sync_id.dart';
import '../task_list.dart';
import '../title_edit.dart';
import '../transcript_edit.dart';

/// Result of [NotesRepository.setTaskDone].
enum TaskTickResult { changed, unchanged, conflict }

/// Local-first access to notes. All reads hide deleted rows.
///
/// A deleted note is erased, not just hidden: its text is blanked and its audio
/// path cleared. Only an empty tombstone (id, sync id, timestamps) stays, so a
/// later backup merge knows the note was deleted instead of bringing it back.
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
            syncId: Value(newSyncId()),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  /// Unconditional low-level write (tests, tools). The app itself uses
  /// [fillTranscript] for the machine and [editTranscript] for the user.
  ///
  /// Writes to a deleted note are ignored, so a transcription or summary that
  /// finishes after the user deleted the note cannot bring its text back.
  Future<void> updateTranscript(int id, String transcript) {
    return (_db.update(
      _db.notes,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).write(
      NotesCompanion(transcript: Value(transcript), updatedAt: Value(_now())),
    );
  }

  /// Stores a machine transcript, but only into a note that has none yet, so a
  /// transcription that finishes late can never replace text the user typed.
  /// Returns false when nothing was written (deleted note or text present).
  Future<bool> fillTranscript(int id, String transcript) async {
    final rows =
        await (_db.update(_db.notes)..where(
              (t) =>
                  t.id.equals(id) &
                  t.deletedAt.isNull() &
                  t.transcript.equals(''),
            ))
            .write(
              NotesCompanion(
                transcript: Value(transcript),
                updatedAt: Value(_now()),
              ),
            );
    return rows > 0;
  }

  /// Saves a transcript the user corrected. The text is normalized (see
  /// [normalizeTranscript]); empty, too long and unchanged text are not saved,
  /// and neither is a deleted note. When [expected] is given the write only
  /// happens if the stored transcript still equals it. Returns true when the
  /// note was changed; that also moves `updatedAt`, so a backup merge treats
  /// the edit as the newest version, and the search index follows by trigger.
  Future<bool> editTranscript(int id, String text, {String? expected}) async {
    final next = normalizeTranscript(text);
    if (next.isEmpty || next.length > kMaxTranscriptChars) return false;
    final rows =
        await (_db.update(_db.notes)..where((t) {
              var c =
                  t.id.equals(id) &
                  t.deletedAt.isNull() &
                  t.transcript.equals(next).not();
              if (expected != null) c = c & t.transcript.equals(expected);
              return c;
            }))
            .write(
              NotesCompanion(transcript: Value(next), updatedAt: Value(_now())),
            );
    return rows > 0;
  }

  /// Sets the note's own title (empty clears it, so the derived title shows
  /// again). Same rules as [editTranscript]: the text is normalized (see
  /// [normalizeTitle]), a title over [kMaxTitleChars] is rejected, an
  /// unchanged title writes nothing (`updatedAt` stays), a deleted note is
  /// ignored. Returns true when the note was changed.
  Future<bool> renameNote(int id, String text) async {
    final next = normalizeTitle(text);
    if (next.length > kMaxTitleChars) return false;
    final rows =
        await (_db.update(_db.notes)..where(
              (t) =>
                  t.id.equals(id) &
                  t.deletedAt.isNull() &
                  t.title.equals(next).not(),
            ))
            .write(
              NotesCompanion(title: Value(next), updatedAt: Value(_now())),
            );
    return rows > 0;
  }

  /// Ticks or unticks task [index] (position in `parseTasks`). [expected] is
  /// the tasks text the caller showed; if the stored text differs (a new
  /// summary arrived meanwhile) nothing is written and [TaskTickResult.conflict]
  /// is returned so the screen can refresh. Only that task's line changes and
  /// `updatedAt` moves; ticking the state a task already has writes nothing.
  Future<TaskTickResult> setTaskDone(
    int id,
    int index,
    bool done, {
    required String expected,
  }) {
    return _db.transaction(() async {
      final note =
          await (_db.select(_db.notes)
                ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
              .getSingleOrNull();
      if (note == null || note.tasks != expected) {
        return TaskTickResult.conflict;
      }
      final next = withTaskDone(note.tasks, index, done);
      if (next == null) return TaskTickResult.conflict;
      if (next == note.tasks) return TaskTickResult.unchanged;
      await (_db.update(_db.notes)..where((t) => t.id.equals(id))).write(
        NotesCompanion(tasks: Value(next), updatedAt: Value(_now())),
      );
      return TaskTickResult.changed;
    });
  }

  /// Erases the note's text and recording reference and removes its timing
  /// records, leaving an empty tombstone. Returns the audio path the note had
  /// so the caller can delete the file, or null if there was none (or the note
  /// does not exist or was already deleted).
  Future<String?> deleteNote(int id) {
    return _db.transaction(() async {
      final note =
          await (_db.select(_db.notes)
                ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
              .getSingleOrNull();
      if (note == null) return null;
      final now = _now();
      await (_db.update(_db.notes)..where((t) => t.id.equals(id))).write(
        NotesCompanion(
          title: const Value(''),
          transcript: const Value(''),
          summary: const Value(''),
          tasks: const Value(''),
          audioPath: const Value(null),
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      await (_db.delete(
        _db.transcriptionRuns,
      )..where((t) => t.noteId.equals(id))).go();
      await (_db.delete(
        _db.summaryRuns,
      )..where((t) => t.noteId.equals(id))).go();
      return note.audioPath;
    });
  }

  /// Notes that exist (deleted ones hidden), or only those with a recording.
  Future<int> countNotes({bool withAudioOnly = false}) async {
    final count = _db.notes.id.count();
    final live = _db.notes.deletedAt.isNull();
    final q = _db.selectOnly(_db.notes)
      ..addColumns([count])
      ..where(withAudioOnly ? live & _db.notes.audioPath.isNotNull() : live);
    return (await q.map((r) => r.read(count)).getSingle()) ?? 0;
  }

  /// The recording path of a live note, or null.
  Future<String?> audioPathOf(int id) async {
    final note = await (_db.select(
      _db.notes,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();
    return note?.audioPath;
  }

  /// Forgets the recording of a live note and keeps transcript, summary and
  /// tasks (D-014). Only when the note still points at [path], so a changed
  /// note is left alone. Returns whether a row changed.
  Future<bool> clearAudio(int id, String path) async {
    final rows =
        await (_db.update(_db.notes)..where(
              (t) =>
                  t.id.equals(id) &
                  t.deletedAt.isNull() &
                  t.audioPath.equals(path),
            ))
            .write(
              NotesCompanion(
                audioPath: const Value(null),
                updatedAt: Value(_now()),
              ),
            );
    return rows > 0;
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
    final q = _db.select(_db.notes)
      ..where((t) => t.id.equals(id) & t.deletedAt.isNull());
    return q.watchSingleOrNull();
  }

  /// When [ifTranscript] is given the summary is only stored if the note's
  /// transcript is still that text, so a summary of an old version cannot land
  /// on a transcript the user has since corrected. Returns true when stored.
  Future<bool> saveSummary(
    int id,
    String summary,
    List<String> tasks, {
    String? ifTranscript,
  }) async {
    final rows =
        await (_db.update(_db.notes)..where((t) {
              var c = t.id.equals(id) & t.deletedAt.isNull();
              if (ifTranscript != null) {
                c = c & t.transcript.equals(ifTranscript);
              }
              return c;
            }))
            .write(
              NotesCompanion(
                summary: Value(summary),
                tasks: Value(storedTasksFromSummary(tasks)),
                updatedAt: Value(_now()),
              ),
            );
    return rows > 0;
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

  /// Builds a safe FTS5 query: every word is quoted (so punctuation cannot
  /// break the syntax) and matched as a prefix. Null when there is nothing to
  /// search for.
  static String? ftsQuery(String raw) {
    final words = raw.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return null;
    return words.map((w) => '"${w.replaceAll('"', '""')}"*').join(' ');
  }

  /// Full-text search over title, transcript, summary and tasks, best match
  /// first. An empty query lists everything.
  Stream<List<Note>> search(String raw) {
    final q = ftsQuery(raw);
    if (q == null) return watchAll();
    return _db
        .customSelect(
          'SELECT n.* FROM notes_fts JOIN notes n ON n.id = notes_fts.rowid '
          'WHERE notes_fts MATCH ? AND n.deleted_at IS NULL '
          'ORDER BY notes_fts.rank',
          variables: [Variable<String>(q)],
          readsFrom: {_db.notes},
        )
        .watch()
        .map((rows) => rows.map((r) => _db.notes.map(r.data)).toList());
  }
}
