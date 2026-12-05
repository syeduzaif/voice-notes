import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:whisper_ggml/whisper_ggml.dart';

import '../../core/log.dart';
import '../notes/notes_providers.dart';
import '../settings/settings_providers.dart';
import '../summarization/summarization_controller.dart';
import 'spike_language.dart';
import 'transcriber.dart';
import 'wav_info.dart';

export 'spike_language.dart';

/// Models offered in the spike. `base` is more accurate but slower and larger.
///
/// `small` is multilingual and noticeably better at Urdu, but ~470 MB to
/// download and slower, so check RAM and RTF on the phone before keeping it.
const spikeModels = [WhisperModel.tiny, WhisperModel.base, WhisperModel.small];

class SelectedLanguage extends Notifier<SpikeLanguage> {
  @override
  SpikeLanguage build() =>
      ref.watch(settingsProvider.select((s) => s.language));

  void select(SpikeLanguage language) =>
      ref.read(settingsProvider.notifier).setLanguage(language);
}

final selectedLanguageProvider =
    NotifierProvider<SelectedLanguage, SpikeLanguage>(SelectedLanguage.new);

class SelectedModel extends Notifier<WhisperModel> {
  @override
  WhisperModel build() =>
      ref.watch(settingsProvider.select((s) => s.whisperModel));

  void select(WhisperModel model) =>
      ref.read(settingsProvider.notifier).setWhisperModel(model);
}

final selectedModelProvider = NotifierProvider<SelectedModel, WhisperModel>(
  SelectedModel.new,
);

final transcriberProvider = Provider<Transcriber>(
  (ref) => WhisperTranscriber(
    model: ref.watch(selectedModelProvider),
    language: ref.watch(selectedLanguageProvider).code,
  ),
);

enum TranscriptionStatus {
  running,
  failed,

  /// The engine finished but heard no speech. The note and its audio are kept;
  /// the note screen offers Try again and typing the text.
  empty,
}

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
      if (result.text.trim().isEmpty) {
        // Nothing to store and no timing row: only a result that reached the
        // note is logged (QA-001).
        state = {...state, noteId: TranscriptionStatus.empty};
        return;
      }
      final stored = await repo.fillTranscript(noteId, result.text);
      // Not stored: the note was deleted or already has text (the user's).
      // Then no timing row either (QA-001): delete promises none remain.
      if (stored) {
        await repo.addRun(
          noteId: noteId,
          model: result.model,
          audio: audio,
          elapsed: result.elapsed,
        );
      }
      if (!ref.mounted) return;
      state = {...state}..remove(noteId);
      if (!stored) return;
      unawaited(
        ref
            .read(summarizationControllerProvider.notifier)
            .autoSummarize(noteId, result.text),
      );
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
