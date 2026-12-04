import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/log.dart';
import '../recording/playback_controller.dart';
import 'notes_providers.dart';

/// Removes a file from disk. A provider so tests can watch what is removed.
final deleteFileProvider = Provider<Future<void> Function(String path)>(
  (ref) => (path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  },
);

final noteDeletionProvider = Provider<NoteDeletion>(NoteDeletion.new);

/// Deletes a note for good: its text is erased in the database (see
/// NotesRepository.deleteNote), its recording is stopped if playing and then
/// removed from disk.
class NoteDeletion {
  NoteDeletion(this._ref);

  final Ref _ref;

  Future<void> delete(int noteId) async {
    final path = await _ref.read(notesRepositoryProvider).deleteNote(noteId);
    if (path == null) return;

    if (_ref.read(playbackControllerProvider) == path) {
      // toggle() on the playing path stops it.
      await _ref.read(playbackControllerProvider.notifier).toggle(path);
    }
    try {
      await _ref.read(deleteFileProvider)(path);
    } catch (e, st) {
      // The note text is already gone; a leftover audio file is logged, not
      // fatal.
      loge('note', 'could not delete the recording file', e, st);
    }
  }
}
