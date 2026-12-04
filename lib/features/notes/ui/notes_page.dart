import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import '../../backup/backup_actions.dart';
import '../../recording/playback_controller.dart';
import '../../transcription/benchmarks_page.dart';
import '../../transcription/transcription_controller.dart';
import '../../recording/recording_controller.dart';
import '../../../core/db/app_database.dart';
import '../note_format.dart';
import '../notes_providers.dart';
import 'delete_note.dart';
import 'note_detail_page.dart';

class NotesPage extends ConsumerWidget {
  const NotesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(notesProvider);
    final status = ref.watch(recordingControllerProvider);
    final playing = ref.watch(playbackControllerProvider);
    final jobs = ref.watch(transcriptionControllerProvider);
    final searching = ref.watch(searchOpenProvider);
    final query = ref.watch(searchQueryProvider);

    ref.listen(recordingControllerProvider, (_, next) {
      final message = switch (next) {
        RecordingStatus.permissionDenied =>
          'Microphone permission is needed to record.',
        RecordingStatus.failed => 'Recording failed. Please try again.',
        _ => null,
      };
      if (message != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: searching
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search notes',
                  border: InputBorder.none,
                ),
                onChanged: ref.read(searchQueryProvider.notifier).set,
              )
            : const Text('Voice Notes'),
        actions: searching
            ? [
                IconButton(
                  tooltip: 'Close search',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    ref.read(searchQueryProvider.notifier).set('');
                    ref.read(searchOpenProvider.notifier).set(false);
                  },
                ),
              ]
            : [
                PopupMenuButton<WhisperModel>(
                  tooltip: 'Whisper model',
                  icon: const Icon(Icons.memory),
                  initialValue: ref.watch(selectedModelProvider),
                  onSelected: ref.read(selectedModelProvider.notifier).select,
                  itemBuilder: (_) => [
                    for (final m in spikeModels)
                      PopupMenuItem(value: m, child: Text(m.modelName)),
                  ],
                ),
                PopupMenuButton<SpikeLanguage>(
                  tooltip: 'Language',
                  icon: const Icon(Icons.translate),
                  initialValue: ref.watch(selectedLanguageProvider),
                  onSelected: ref
                      .read(selectedLanguageProvider.notifier)
                      .select,
                  itemBuilder: (_) => [
                    for (final l in SpikeLanguage.values)
                      PopupMenuItem(value: l, child: Text(l.label)),
                  ],
                ),
                IconButton(
                  tooltip: 'Benchmarks',
                  icon: const Icon(Icons.speed),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const BenchmarksPage(),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Search',
                  icon: const Icon(Icons.search),
                  onPressed: () =>
                      ref.read(searchOpenProvider.notifier).set(true),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More',
                  onSelected: (v) {
                    if (v == 'export') {
                      exportBackup(context, ref, BackupDestination.saveToFile);
                    }
                    if (v == 'share') {
                      exportBackup(context, ref, BackupDestination.share);
                    }
                    if (v == 'import') importBackup(context, ref);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'export',
                      child: Text('Save backup to file'),
                    ),
                    PopupMenuItem(value: 'share', child: Text('Share backup')),
                    PopupMenuItem(
                      value: 'import',
                      child: Text('Import backup'),
                    ),
                  ],
                ),
              ],
      ),
      body: notes.when(
        data: (items) => items.isEmpty
            ? Center(
                child: Text(
                  query.trim().isNotEmpty
                      ? 'No notes match "$query"'
                      : 'Tap the mic to record your first note',
                ),
              )
            : ListView.builder(
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final note = items[i];
                  final path = note.audioPath;
                  return ListTile(
                    title: Text(
                      noteTitle(
                        title: note.title,
                        summary: note.summary,
                        transcript: note.transcript,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      _subtitle(note, jobs[note.id]),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onLongPress: () =>
                        confirmAndDeleteNote(context, ref, note.id),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => NoteDetailPage(noteId: note.id),
                      ),
                    ),
                    trailing: path == null
                        ? null
                        : IconButton(
                            tooltip: playing == path ? 'Stop' : 'Play',
                            icon: Icon(
                              playing == path ? Icons.stop : Icons.play_arrow,
                            ),
                            onPressed: () => ref
                                .read(playbackControllerProvider.notifier)
                                .toggle(path),
                          ),
                  );
                },
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load notes: $e')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            ref.read(recordingControllerProvider.notifier).toggle(),
        icon: Icon(
          status == RecordingStatus.recording ? Icons.stop : Icons.mic,
        ),
        label: Text(status == RecordingStatus.recording ? 'Stop' : 'Record'),
      ),
    );
  }
}

String _subtitle(Note note, TranscriptionStatus? job) {
  if (job == TranscriptionStatus.running) return 'Transcribing...';
  if (job == TranscriptionStatus.failed) {
    return 'Transcription failed. Tap to retry.';
  }
  final date = friendlyDate(note.createdAt, now: DateTime.now());
  final text = note.summary.isNotEmpty ? note.summary : note.transcript;
  return text.isEmpty ? date : '$date\n$text';
}
