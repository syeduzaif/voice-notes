import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../first_run/first_run_controller.dart';
import '../notes/notes_providers.dart';
import '../recording/playback_controller.dart';
import '../settings/settings_providers.dart';
import '../summarization/summarization_controller.dart';
import '../transcription/transcription_controller.dart';
import 'storage_service.dart';

final storageLocationsProvider = Provider<StorageLocations>(
  (ref) => DeviceStorageLocations(),
);

final storageServiceProvider = Provider<StorageService>(
  (ref) => StorageService(
    store: ref.watch(modelStoreProvider),
    locations: ref.watch(storageLocationsProvider),
  ),
);

/// Sizes for the Storage screen. Re-read with `ref.invalidate` after a delete.
final storageReportProvider = FutureProvider.autoDispose<StorageReport>((
  ref,
) async {
  final repo = ref.read(notesRepositoryProvider);
  final speech = ref.read(settingsProvider).whisperModel;
  return ref
      .read(storageServiceProvider)
      .scan(
        selectedSpeech: speech,
        noteCount: await repo.countNotes(),
        audioNoteCount: await repo.countNotes(withAudioOnly: true),
      );
});

/// True while a transcription or a summary runs: a model file may be open, so
/// deleting it waits until the run ends.
final modelsInUseProvider = Provider<bool>((ref) {
  bool running<T>(Map<int, T> m, T running) =>
      m.values.any((v) => v == running);
  return running(
        ref.watch(transcriptionControllerProvider),
        TranscriptionStatus.running,
      ) ||
      running(
        ref.watch(summarizationControllerProvider),
        SummaryStatus.running,
      );
});

final recordingDeletionProvider = Provider<RecordingDeletion>(
  RecordingDeletion.new,
);

/// Deletes one note's recording and keeps its text (D-014). The file goes
/// first: if that fails the note still points at it and can try again; a
/// failure after it leaves a missing file, which every screen already
/// tolerates.
class RecordingDeletion {
  RecordingDeletion(this._ref);

  final Ref _ref;

  /// Size of the note's recording for the confirm text (0 when the file is
  /// gone), or null when the note has no recording.
  Future<int?> sizeFor(int noteId) async {
    final path = await _ref.read(notesRepositoryProvider).audioPathOf(noteId);
    if (path == null) return null;
    return await _ref.read(storageServiceProvider).recordingSize(path) ?? 0;
  }

  /// Returns true when the note no longer has a recording. Throws when the
  /// file could not be removed.
  Future<bool> delete(int noteId) async {
    final repo = _ref.read(notesRepositoryProvider);
    final path = await repo.audioPathOf(noteId);
    if (path == null) return false;
    if (_ref.read(playbackControllerProvider) == path) {
      await _ref.read(playbackControllerProvider.notifier).toggle(path);
    }
    final removed = await _ref
        .read(storageServiceProvider)
        .deleteRecording(path);
    // Outside the app's audio folder: never touched, and the note keeps it.
    if (!removed) throw StateError('recording is outside the audio folder');
    return repo.clearAudio(noteId, path);
  }
}

/// Deletes a model and drops the loaded summary engine so the space is freed
/// and the next summary asks before downloading again.
Future<void> deleteModelFile(WidgetRef ref, String id) async {
  await ref.read(storageServiceProvider).deleteModel(id);
  ref.invalidate(summarizerProvider);
  ref.invalidate(storageReportProvider);
}
