import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:whisper_ggml/whisper_ggml.dart';

import '../../core/log.dart';
import '../notes/notes_providers.dart';
import 'transcriber.dart';
import 'wav_info.dart';

/// Models offered in the spike. `base` is more accurate but slower and larger.
const spikeModels = [WhisperModel.tiny, WhisperModel.base];

class SelectedModel extends Notifier<WhisperModel> {
  @override
  WhisperModel build() => WhisperModel.tiny;

  void select(WhisperModel model) => state = model;
}

final selectedModelProvider = NotifierProvider<SelectedModel, WhisperModel>(
  SelectedModel.new,
);

final transcriberProvider = Provider<Transcriber>(
  (ref) => WhisperTranscriber(model: ref.watch(selectedModelProvider)),
);

enum TranscriptionStatus { running, failed }

/// Per-note transcription state. A note absent from the map is idle: either
/// transcribed already or never started.
class TranscriptionController extends Notifier<Map<int, TranscriptionStatus>> {
  @override
  Map<int, TranscriptionStatus> build() => const {};

  Future<void> transcribe(int noteId, String audioPath) async {
    if (state[noteId] == TranscriptionStatus.running) return;
    state = {...state, noteId: TranscriptionStatus.running};
    try {
      final audio = await wavDuration(audioPath);
      final file = File(audioPath);
      final exists = await file.exists();
      logd(
        'stt',
        'note $noteId start: exists=$exists '
            'bytes=${exists ? await file.length() : 0} '
            'audio=${audio.inMilliseconds}ms',
      );
      if (!ref.mounted) return;
      final result = await ref.read(transcriberProvider).transcribe(audioPath);
      logd(
        'stt',
        'note $noteId engine done: model=${result.model} '
            'elapsed=${result.elapsed.inMilliseconds}ms '
            'textChars=${result.text.length}',
      );
      if (!ref.mounted) return;
      final repo = ref.read(notesRepositoryProvider);
      await repo.updateTranscript(noteId, result.text);
      await repo.addRun(
        noteId: noteId,
        model: result.model,
        audio: audio,
        elapsed: result.elapsed,
      );
      if (!ref.mounted) return;
      state = {...state}..remove(noteId);
    } catch (e, st) {
      loge('stt', 'note $noteId failed', e, st);
      if (!ref.mounted) return;
      state = {...state, noteId: TranscriptionStatus.failed};
    }
  }
}

final transcriptionControllerProvider =
    NotifierProvider<TranscriptionController, Map<int, TranscriptionStatus>>(
      TranscriptionController.new,
    );
