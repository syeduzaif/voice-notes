import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../summarization/summarization_controller.dart';
import '../../summarization/summarizer.dart';
import '../../transcription/transcription_controller.dart';
import '../note_format.dart';
import '../notes_providers.dart';
import 'delete_note.dart';

class NoteDetailPage extends ConsumerWidget {
  const NoteDetailPage({required this.noteId, super.key});

  final int noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = ref.watch(noteProvider(noteId)).value;
    final sumStatus = ref.watch(summarizationControllerProvider)[noteId];
    final sttStatus = ref.watch(transcriptionControllerProvider)[noteId];
    final model = ref.watch(selectedSummaryModelProvider);

    if (note == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }

    final tasks = note.tasks.isEmpty ? <String>[] : note.tasks.split('\n');
    final audio = note.audioPath;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Note'),
        actions: [
          IconButton(
            tooltip: 'Delete note',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final deleted = await confirmAndDeleteNote(context, ref, noteId);
              if (deleted && context.mounted) Navigator.of(context).pop();
            },
          ),
          PopupMenuButton<SummaryModel>(
            tooltip: 'Summary model',
            icon: const Icon(Icons.auto_awesome),
            initialValue: model,
            onSelected: ref.read(selectedSummaryModelProvider.notifier).select,
            itemBuilder: (_) => [
              for (final m in SummaryModel.values)
                PopupMenuItem(
                  value: m,
                  child: Text('${m.label} (${m.megabytes} MB)'),
                ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            noteTitle(
              title: note.title,
              summary: note.summary,
              transcript: note.transcript,
            ),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(friendlyDate(note.createdAt, now: DateTime.now())),
          const SizedBox(height: 16),
          const _Heading('Transcript'),
          if (sttStatus == TranscriptionStatus.running)
            const Text('Transcribing...')
          else if (note.transcript.isEmpty)
            Row(
              children: [
                const Expanded(child: Text('No transcript yet.')),
                if (audio != null)
                  TextButton(
                    onPressed: () => ref
                        .read(transcriptionControllerProvider.notifier)
                        .transcribe(note.id, audio),
                    child: Text(
                      sttStatus == TranscriptionStatus.failed
                          ? 'Retry'
                          : 'Transcribe',
                    ),
                  ),
              ],
            )
          else
            SelectableText(note.transcript),
          const SizedBox(height: 24),
          const _Heading('Summary'),
          if (sumStatus == SummaryStatus.running)
            const Text('Summarizing on your phone...')
          else if (note.summary.isNotEmpty)
            SelectableText(note.summary)
          else
            const Text('No summary yet.'),
          if (tasks.isNotEmpty) ...[
            const SizedBox(height: 24),
            const _Heading('Tasks'),
            for (final t in tasks) Text('• $t'),
          ],
          const SizedBox(height: 24),
          if (note.transcript.isNotEmpty && sumStatus != SummaryStatus.running)
            FilledButton.icon(
              icon: const Icon(Icons.auto_awesome),
              onPressed: () =>
                  _summarize(context, ref, note.id, note.transcript),
              label: Text(
                sumStatus == SummaryStatus.failed
                    ? 'Retry summary'
                    : note.summary.isEmpty
                    ? 'Summarize'
                    : 'Summarize again',
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _summarize(
    BuildContext context,
    WidgetRef ref,
    int id,
    String transcript,
  ) async {
    final summarizer = ref.read(summarizerProvider);
    final model = ref.read(selectedSummaryModelProvider);
    if (!await summarizer.isReady()) {
      if (!context.mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Download summary model?'),
          content: Text(
            '${model.label} is ${model.megabytes} MB. It is downloaded once '
            'and then runs entirely on your phone. Use Wi-Fi if you can.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Download'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await ref
        .read(summarizationControllerProvider.notifier)
        .summarize(id, transcript);
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}
