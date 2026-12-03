import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notes/notes_providers.dart';
import 'transcriber.dart';
import 'wav_info.dart';

final transcriberProvider = Provider<Transcriber>(
  (ref) => WhisperTranscriber(),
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
      if (!ref.mounted) return;
      final result = await ref.read(transcriberProvider).transcribe(audioPath);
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
    } catch (_) {
      if (!ref.mounted) return;
      state = {...state, noteId: TranscriptionStatus.failed};
    }
  }
}

final transcriptionControllerProvider =
    NotifierProvider<TranscriptionController, Map<int, TranscriptionStatus>>(
      TranscriptionController.new,
    );
