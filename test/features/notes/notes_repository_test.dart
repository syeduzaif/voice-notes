import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';
import 'package:voice_notes_local/features/notes/note_format.dart';
import 'package:voice_notes_local/features/notes/task_list.dart';
import 'package:voice_notes_local/features/notes/transcript_edit.dart';

void main() {
  late AppDatabase db;
  late NotesRepository repo;
  var tick = 0;

  setUp(() {
    db = AppDatabase.inMemory();
    tick = 0;
    repo = NotesRepository(
      db,
      clock: () => DateTime(2026, 1, 1).add(Duration(minutes: tick++)),
    );
  });

  tearDown(() => db.close());

  test('creates notes and lists newest first', () async {
    await repo.create(title: 'first');
    await repo.create(title: 'second');
    final notes = await repo.watchAll().first;
    expect(notes.map((n) => n.title), ['second', 'first']);
  });

  group('deleting a note', () {
    Future<int> noteWithEverything() async {
      final id = await repo.create(title: 'Secret plan', audioPath: '/a/x.wav');
      await repo.updateTranscript(id, 'buy the passport tomorrow');
      await repo.saveSummary(id, 'Passport errand', ['Buy passport']);
      await repo.addRun(
        noteId: id,
        model: 'tiny',
        audio: const Duration(seconds: 5),
        elapsed: const Duration(seconds: 1),
      );
      await repo.addSummaryRun(
        noteId: id,
        model: 'qwen',
        inputChars: 10,
        outputChars: 5,
        elapsed: const Duration(seconds: 2),
      );
      return id;
    }

    test('hides the note from the list', () async {
      final id = await noteWithEverything();
      await repo.deleteNote(id);
      expect(await repo.watchAll().first, isEmpty);
      expect(await repo.watchOne(id).first, isNull);
    });

    test(
      'erases the text and recording reference, not just hides it',
      () async {
        final id = await noteWithEverything();
        await repo.deleteNote(id);

        final row = (await db.select(db.notes).get()).single;
        expect(row.title, '');
        expect(row.transcript, '');
        expect(row.summary, '');
        expect(row.tasks, '');
        expect(row.audioPath, isNull);
        expect(row.deletedAt, isNotNull);
      },
    );

    test('keeps an empty tombstone with its sync id', () async {
      final id = await noteWithEverything();
      final before = (await db.select(db.notes).get()).single.syncId;
      await repo.deleteNote(id);
      final row = (await db.select(db.notes).get()).single;
      expect(row.syncId, before);
      expect(row.updatedAt, row.deletedAt);
    });

    test('returns the audio path so the file can be removed', () async {
      final id = await noteWithEverything();
      expect(await repo.deleteNote(id), '/a/x.wav');
    });

    test('returns null for a note with no recording', () async {
      final id = await repo.create(title: 'typed');
      expect(await repo.deleteNote(id), isNull);
    });

    test('returns null for a missing or already deleted note', () async {
      final id = await noteWithEverything();
      expect(await repo.deleteNote(999), isNull);
      await repo.deleteNote(id);
      expect(await repo.deleteNote(id), isNull);
    });

    test('removes its timing records', () async {
      final id = await noteWithEverything();
      await repo.deleteNote(id);
      expect(await db.select(db.transcriptionRuns).get(), isEmpty);
      expect(await db.select(db.summaryRuns).get(), isEmpty);
    });

    test('leaves other notes alone', () async {
      final keep = await repo.create(title: 'Keep me', audioPath: '/a/k.wav');
      final id = await noteWithEverything();
      await repo.deleteNote(id);
      final left = await repo.watchAll().first;
      expect(left.single.id, keep);
      expect(left.single.audioPath, '/a/k.wav');
    });

    test('removes the text from the search index', () async {
      final id = await noteWithEverything();
      expect(await repo.search('passport').first, hasLength(1));
      await repo.deleteNote(id);
      expect(await repo.search('passport').first, isEmpty);
      final raw = await db
          .customSelect(
            "SELECT count(*) AS c FROM notes_fts WHERE notes_fts MATCH 'passport'",
          )
          .getSingle();
      expect(raw.read<int>('c'), 0, reason: 'also gone from the index itself');
    });

    test('a late transcript or summary cannot bring the text back', () async {
      final id = await noteWithEverything();
      await repo.deleteNote(id);

      await repo.updateTranscript(id, 'late transcript');
      await repo.saveSummary(id, 'late summary', ['late task']);

      final row = (await db.select(db.notes).get()).single;
      expect(row.transcript, '');
      expect(row.summary, '');
      expect(row.tasks, '');
    });
  });

  test('updating the transcript bumps updatedAt', () async {
    final id = await repo.create();
    final before = (await repo.watchAll().first).single.updatedAt;
    await repo.updateTranscript(id, 'hello world');
    final after = (await repo.watchAll().first).single;
    expect(after.transcript, 'hello world');
    expect(after.updatedAt.isAfter(before), isTrue);
  });

  group('editing a transcript', () {
    Future<Note> only() async => (await db.select(db.notes).get()).single;

    test(
      'saves the text, moves updatedAt and the search index follows',
      () async {
        final id = await repo.create();
        await repo.updateTranscript(id, 'buy mlik');
        final before = (await only()).updatedAt;

        expect(await repo.editTranscript(id, 'buy milk'), isTrue);

        final note = await only();
        expect(note.transcript, 'buy milk');
        expect(note.updatedAt.isAfter(before), isTrue);
        expect(await repo.search('milk').first, hasLength(1));
        expect(await repo.search('mlik').first, isEmpty);
      },
    );

    test('normalizes the text it stores', () async {
      final id = await repo.create();
      await repo.updateTranscript(id, 'x');
      await repo.editTranscript(id, '  one\r\ntwo  ');
      expect((await only()).transcript, 'one\ntwo');
    });

    test('empty and too long text are refused', () async {
      final id = await repo.create();
      await repo.updateTranscript(id, 'keep me');
      expect(await repo.editTranscript(id, '  \n'), isFalse);
      expect(
        await repo.editTranscript(id, 'a' * (kMaxTranscriptChars + 1)),
        isFalse,
      );
      expect((await only()).transcript, 'keep me');
    });

    test('unchanged text does not touch updatedAt', () async {
      final id = await repo.create();
      await repo.updateTranscript(id, 'same');
      final before = (await only()).updatedAt;
      expect(await repo.editTranscript(id, 'same '), isFalse);
      expect((await only()).updatedAt, before);
    });

    test('a deleted note ignores edits and stays empty', () async {
      final id = await repo.create();
      await repo.updateTranscript(id, 'secret');
      await repo.deleteNote(id);
      expect(await repo.editTranscript(id, 'back again'), isFalse);
      expect((await only()).transcript, '');
    });

    test('expected text guards against a note that changed', () async {
      final id = await repo.create();
      await repo.updateTranscript(id, 'current');
      expect(await repo.editTranscript(id, 'mine', expected: 'old'), isFalse);
      expect(
        await repo.editTranscript(id, 'mine', expected: 'current'),
        isTrue,
      );
      expect((await only()).transcript, 'mine');
    });

    test('a late machine transcript never replaces the user text', () async {
      final id = await repo.create();
      expect(await repo.fillTranscript(id, 'machine one'), isTrue);
      await repo.editTranscript(id, 'user fixed');
      expect(await repo.fillTranscript(id, 'machine two'), isFalse);
      expect((await only()).transcript, 'user fixed');
    });

    test('fillTranscript ignores a deleted note', () async {
      final id = await repo.create();
      await repo.deleteNote(id);
      expect(await repo.fillTranscript(id, 'late'), isFalse);
      expect((await only()).transcript, '');
    });

    test('a summary of an old transcript is not stored', () async {
      final id = await repo.create();
      await repo.updateTranscript(id, 'old text');
      await repo.editTranscript(id, 'new text');
      expect(
        await repo.saveSummary(id, 'old summary', [
          't',
        ], ifTranscript: 'old text'),
        isFalse,
      );
      expect((await only()).summary, '');
      expect(
        await repo.saveSummary(id, 'new summary', [
          't',
        ], ifTranscript: 'new text'),
        isTrue,
      );
      expect((await only()).summary, 'new summary');
    });
  });

  group('renaming a note', () {
    Future<Note> read(int id) =>
        (db.select(db.notes)..where((t) => t.id.equals(id))).getSingle();

    test('trims, turns newlines into spaces and sets updatedAt', () async {
      final id = await repo.create();
      final before = (await read(id)).updatedAt;
      expect(await repo.renameNote(id, '  Weekly\nplan  '), isTrue);
      final n = await read(id);
      expect(n.title, 'Weekly plan');
      expect(n.updatedAt.isAfter(before), isTrue);
    });

    test('rejects more than 100 characters and writes nothing', () async {
      final id = await repo.create(title: 'Keep');
      expect(await repo.renameNote(id, 'a' * 101), isFalse);
      expect((await read(id)).title, 'Keep');
      expect(await repo.renameNote(id, 'a' * 100), isTrue);
    });

    test('an unchanged title writes nothing', () async {
      final id = await repo.create(title: 'Plan');
      final before = (await read(id)).updatedAt;
      expect(await repo.renameNote(id, ' Plan '), isFalse);
      expect((await read(id)).updatedAt, before);
    });

    test(
      'empty or whitespace stores empty and the title is derived again',
      () async {
        final id = await repo.create(title: 'Plan');
        await repo.updateTranscript(id, 'call the bank tomorrow');
        expect(await repo.renameNote(id, ' \n '), isTrue);
        final n = await read(id);
        expect(n.title, '');
        expect(
          noteTitle(
            title: n.title,
            summary: n.summary,
            transcript: n.transcript,
          ),
          'call the bank tomorrow',
        );
        // Clearing an already derived title is a no-op.
        expect(await repo.renameNote(id, ''), isFalse);
      },
    );

    test('a deleted note ignores the rename', () async {
      final id = await repo.create(title: 'x');
      await repo.deleteNote(id);
      expect(await repo.renameNote(id, 'Back again'), isFalse);
      expect((await read(id)).title, '');
    });

    test('Urdu title is stored', () async {
      final id = await repo.create();
      await repo.renameNote(id, '\u062F\u0648\u062F\u06BE');
      expect((await read(id)).title, '\u062F\u0648\u062F\u06BE');
    });
  });

  group('ticking tasks', () {
    Future<Note> read(int id) =>
        (db.select(db.notes)..where((t) => t.id.equals(id))).getSingle();

    Future<int> withTasks() async {
      final id = await repo.create();
      await repo.updateTranscript(id, 'x');
      await repo.saveSummary(id, 'S', ['one', 'two', 'three']);
      return id;
    }

    test('ticking task 2 of 3 changes only that line and updatedAt', () async {
      final id = await withTasks();
      final before = await read(id);
      final r = await repo.setTaskDone(id, 1, true, expected: before.tasks);
      expect(r, TaskTickResult.changed);
      final after = await read(id);
      expect(after.tasks, 'one\n[x] two\nthree');
      expect(after.updatedAt.isAfter(before.updatedAt), isTrue);
      expect(after.summary, before.summary);
      expect(after.transcript, before.transcript);
    });

    test('unticking restores the original line', () async {
      final id = await withTasks();
      final original = (await read(id)).tasks;
      await repo.setTaskDone(id, 1, true, expected: original);
      final ticked = (await read(id)).tasks;
      await repo.setTaskDone(id, 1, false, expected: ticked);
      expect((await read(id)).tasks, original);
    });

    test('ticking the state it already has writes nothing', () async {
      final id = await withTasks();
      final before = await read(id);
      final r = await repo.setTaskDone(id, 0, false, expected: before.tasks);
      expect(r, TaskTickResult.unchanged);
      expect((await read(id)).updatedAt, before.updatedAt);
    });

    test(
      'a changed tasks column is a conflict and nothing is written',
      () async {
        final id = await withTasks();
        final stale = (await read(id)).tasks;
        await repo.saveSummary(id, 'New', ['fresh a', 'fresh b']);
        final r = await repo.setTaskDone(id, 0, true, expected: stale);
        expect(r, TaskTickResult.conflict);
        expect((await read(id)).tasks, 'fresh a\nfresh b');
      },
    );

    test('a bad index or a deleted note is a conflict', () async {
      final id = await withTasks();
      final t = (await read(id)).tasks;
      expect(
        await repo.setTaskDone(id, 9, true, expected: t),
        TaskTickResult.conflict,
      );
      await repo.deleteNote(id);
      expect(
        await repo.setTaskDone(id, 0, true, expected: t),
        TaskTickResult.conflict,
      );
    });

    test('a new summary clears ticks', () async {
      final id = await withTasks();
      await repo.setTaskDone(id, 0, true, expected: (await read(id)).tasks);
      await repo.saveSummary(id, 'S2', ['one', 'two']);
      expect(parseTasks((await read(id)).tasks).any((t) => t.done), isFalse);
    });

    test('a summary task starting with the marker is stored open', () async {
      final id = await repo.create();
      await repo.saveSummary(id, 'S', ['[x] sneaky', 'plain']);
      expect((await read(id)).tasks, 'sneaky\nplain');
    });

    test('deleting a note erases its ticked tasks', () async {
      final id = await withTasks();
      await repo.setTaskDone(id, 0, true, expected: (await read(id)).tasks);
      await repo.renameNote(id, 'Private title');
      await repo.deleteNote(id);
      final n = await read(id);
      expect(n.tasks, '');
      expect(n.title, '');
    });
  });
}
