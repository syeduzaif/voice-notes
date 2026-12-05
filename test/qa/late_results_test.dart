// QA pass 1: a transcription or summary that finishes after the note was
// deleted or edited must leave no trace.
import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/summarization/summarization_controller.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';
import 'package:voice_notes_local/features/transcription/transcriber.dart';
import 'package:voice_notes_local/features/transcription/transcription_controller.dart';
import 'package:voice_notes_local/features/transcription/wav_info.dart';

class _SlowTranscriber implements Transcriber {
  final gate = Completer<void>();
  @override
  Future<TranscriptionResult> transcribe(String audioPath) async {
    await gate.future;
    return const TranscriptionResult(
      text: 'buy milk tomorrow',
      elapsed: Duration(seconds: 2),
      model: 'tiny',
    );
  }
}

class _SlowSummarizer implements Summarizer {
  final gate = Completer<void>();
  @override
  Future<bool> isReady() async => true;
  @override
  Future<SummaryResult> summarize(String transcript) async {
    await gate.future;
    return const SummaryResult(
      summary: 'Buy milk.',
      tasks: ['Buy milk'],
      elapsed: Duration(seconds: 1),
      model: 'qwen',
      outputChars: 10,
    );
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  late AppDatabase db;
  late Directory tmp;
  late String wav;

  setUp(() async {
    db = AppDatabase.inMemory();
    tmp = await Directory.systemTemp.createTemp('qa');
    wav = '${tmp.path}/a.wav';
    await File(wav).writeAsBytes(List.filled(kWavHeaderBytes + 160000, 0));
  });
  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  ProviderContainer make(List overrides) {
    final c = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db), ...overrides.cast()],
    );
    addTearDown(c.dispose);
    return c;
  }

  test(
    'late transcription does not bring text back into a deleted note',
    () async {
      final t = _SlowTranscriber();
      final c = make([transcriberProvider.overrideWithValue(t)]);
      final repo = c.read(notesRepositoryProvider);
      final id = await repo.create(audioPath: wav);
      final running = c
          .read(transcriptionControllerProvider.notifier)
          .transcribe(id, wav);
      await repo.deleteNote(id);
      t.gate.complete();
      await running;
      final note = (await db.select(db.notes).get()).single;
      expect(note.transcript, '');
      expect(note.deletedAt, isNotNull);
    },
  );

  test(
    'BUG QA-001: late transcription leaves a timing row for a deleted note',
    () async {
      final t = _SlowTranscriber();
      final c = make([transcriberProvider.overrideWithValue(t)]);
      final repo = c.read(notesRepositoryProvider);
      final id = await repo.create(audioPath: wav);
      final running = c
          .read(transcriptionControllerProvider.notifier)
          .transcribe(id, wav);
      await repo.deleteNote(id);
      t.gate.complete();
      await running;
      // Delete promises that the note's timing records are removed too.
      expect(await db.select(db.transcriptionRuns).get(), isEmpty);
    },
  );

  test('late summary does not land on a deleted note', () async {
    final s = _SlowSummarizer();
    final c = make([summarizerProvider.overrideWithValue(s)]);
    final repo = c.read(notesRepositoryProvider);
    final id = await repo.create();
    await repo.updateTranscript(id, 'buy milk tomorrow morning please');
    final running = c
        .read(summarizationControllerProvider.notifier)
        .summarize(id, 'buy milk tomorrow morning please');
    await repo.deleteNote(id);
    s.gate.complete();
    await running;
    final note = (await db.select(db.notes).get()).single;
    expect(note.summary, '');
    expect(note.tasks, '');
  });

  test(
    'BUG QA-001b: late summary leaves a timing row for a deleted note',
    () async {
      final s = _SlowSummarizer();
      final c = make([summarizerProvider.overrideWithValue(s)]);
      final repo = c.read(notesRepositoryProvider);
      final id = await repo.create();
      await repo.updateTranscript(id, 'buy milk tomorrow morning please');
      final running = c
          .read(summarizationControllerProvider.notifier)
          .summarize(id, 'buy milk tomorrow morning please');
      await repo.deleteNote(id);
      s.gate.complete();
      await running;
      expect(await db.select(db.summaryRuns).get(), isEmpty);
    },
  );

  test(
    'summary of an old transcript is dropped after the user edits it',
    () async {
      final s = _SlowSummarizer();
      final c = make([summarizerProvider.overrideWithValue(s)]);
      final repo = c.read(notesRepositoryProvider);
      final id = await repo.create();
      await repo.updateTranscript(id, 'buy milk tomorrow morning please');
      final running = c
          .read(summarizationControllerProvider.notifier)
          .summarize(id, 'buy milk tomorrow morning please');
      expect(
        await repo.editTranscript(id, 'buy bread tomorrow morning please'),
        isTrue,
      );
      s.gate.complete();
      await running;
      final note = (await db.select(db.notes).get()).single;
      expect(note.summary, '');
      expect(note.transcript, 'buy bread tomorrow morning please');
      // QA-002: no timing row, and the controller remembers the drop so the
      // note screen can show a hint.
      expect(await db.select(db.summaryRuns).get(), isEmpty);
      expect(
        c.read(summarizationControllerProvider)[id],
        SummaryStatus.dropped,
      );
    },
  );
}
