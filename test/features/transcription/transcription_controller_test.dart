import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whisper_ggml/whisper_ggml.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/transcription/transcriber.dart';
import 'package:voice_notes_local/features/transcription/transcription_controller.dart';
import 'package:voice_notes_local/features/transcription/wav_info.dart';

class FakeTranscriber implements Transcriber {
  FakeTranscriber({this.fail = false});
  final bool fail;

  @override
  Future<TranscriptionResult> transcribe(String audioPath) async {
    if (fail) throw StateError('engine crashed');
    return const TranscriptionResult(
      text: 'buy milk tomorrow',
      elapsed: Duration(seconds: 2),
      model: 'tiny',
    );
  }
}

void main() {
  modelSelectionTests();
  languageSelectionTests();

  late AppDatabase db;
  late Directory tmp;
  late String wavPath;

  setUp(() async {
    db = AppDatabase.inMemory();
    tmp = await Directory.systemTemp.createTemp('wav');
    wavPath = '${tmp.path}/a.wav';
    // 5 s of audio: header + 160000 bytes.
    await File(wavPath).writeAsBytes(List.filled(kWavHeaderBytes + 160000, 0));
  });

  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  ProviderContainer containerWith(Transcriber t) {
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        transcriberProvider.overrideWithValue(t),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test(
    'a finished transcription does not overwrite text the user typed',
    () async {
      final c = containerWith(FakeTranscriber());
      final repo = c.read(notesRepositoryProvider);
      final id = await repo.create(audioPath: wavPath);
      await repo.updateTranscript(id, 'typed by hand');

      await c
          .read(transcriptionControllerProvider.notifier)
          .transcribe(id, wavPath);

      expect(
        (await db.select(db.notes).get()).single.transcript,
        'typed by hand',
      );
      expect(c.read(transcriptionControllerProvider), isEmpty);
    },
  );

  test('success saves transcript and a benchmark run', () async {
    final c = containerWith(FakeTranscriber());
    final id = await c.read(notesRepositoryProvider).create(audioPath: wavPath);

    await c
        .read(transcriptionControllerProvider.notifier)
        .transcribe(id, wavPath);

    final note = (await db.select(db.notes).get()).single;
    expect(note.transcript, 'buy milk tomorrow');
    final run = (await db.select(db.transcriptionRuns).get()).single;
    expect(run.audioMs, 5000);
    expect(run.elapsedMs, 2000);
    expect(run.model, 'tiny');
    expect(c.read(transcriptionControllerProvider), isEmpty);
  });

  test('engine failure marks the note failed and saves nothing', () async {
    final c = containerWith(FakeTranscriber(fail: true));
    final id = await c.read(notesRepositoryProvider).create(audioPath: wavPath);

    await c
        .read(transcriptionControllerProvider.notifier)
        .transcribe(id, wavPath);

    expect(
      c.read(transcriptionControllerProvider)[id],
      TranscriptionStatus.failed,
    );
    expect(await db.select(db.transcriptionRuns).get(), isEmpty);
    expect((await db.select(db.notes).get()).single.transcript, isEmpty);
  });
}

void modelSelectionTests() {
  test('selected model defaults to tiny and can switch to base', () {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final c = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(c.dispose);
    expect(c.read(selectedModelProvider), WhisperModel.tiny);
    c.read(selectedModelProvider.notifier).select(WhisperModel.base);
    expect(c.read(selectedModelProvider), WhisperModel.base);
  });
}

void languageSelectionTests() {
  test('language defaults to auto-detect and can be set to Urdu', () {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final c = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(c.dispose);
    expect(c.read(selectedLanguageProvider), SpikeLanguage.auto);
    expect(c.read(selectedLanguageProvider).code, 'auto');
    c.read(selectedLanguageProvider.notifier).select(SpikeLanguage.english);
    expect(c.read(selectedLanguageProvider).code, 'en');
  });
}
