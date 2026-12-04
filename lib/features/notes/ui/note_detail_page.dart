import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../summarization/summarization_controller.dart';
import '../../summarization/summarizer.dart';
import '../../transcription/transcription_controller.dart';
import '../note_format.dart';
import '../notes_providers.dart';
import '../transcript_edit.dart';
import 'delete_note.dart';
import 'share_note_sheet.dart';

class NoteDetailPage extends ConsumerStatefulWidget {
  const NoteDetailPage({required this.noteId, super.key});

  final int noteId;

  @override
  ConsumerState<NoteDetailPage> createState() => _NoteDetailPageState();
}

class _NoteDetailPageState extends ConsumerState<NoteDetailPage> {
  final _draft = TextEditingController();
  var _editing = false;
  // Transcript as it was when editing started; also the "expected" value for
  // the save, so a changed note is never overwritten blindly.
  var _original = '';
  // Set after an edit saved while a summary exists. In memory only: the
  // "Summarize again" button stays available after a restart.
  var _summaryStale = false;

  int get noteId => widget.noteId;

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  bool get _dirty => _editing && _draft.text != _original;

  void _startEdit(String transcript) {
    _original = transcript;
    _draft.text = transcript;
    setState(() => _editing = true);
  }

  Future<bool> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard your changes?'),
        content: const Text('The edited transcript has not been saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _cancelEdit() async {
    if (_dirty && !await _confirmDiscard()) return;
    if (mounted) setState(() => _editing = false);
  }

  Future<void> _saveEdit(Note note) async {
    final repo = ref.read(notesRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final saved = await repo.editTranscript(
      noteId,
      _draft.text,
      expected: _original,
    );
    if (!mounted) return;
    if (!saved) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not save. The note changed or was deleted.'),
        ),
      );
      return;
    }
    final newText = normalizeTranscript(_draft.text);
    final hadSummary = note.summary.isNotEmpty || note.tasks.isNotEmpty;
    final previous = _original;
    setState(() {
      _editing = false;
      _summaryStale = hadSummary;
    });
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Transcript saved'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            final undone = await repo.editTranscript(
              noteId,
              previous,
              expected: newText,
            );
            if (undone && mounted) setState(() => _summaryStale = false);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final note = ref.watch(noteProvider(noteId)).value;
    final sumStatus = ref.watch(summarizationControllerProvider)[noteId];
    final sttStatus = ref.watch(transcriptionControllerProvider)[noteId];
    final model = ref.watch(selectedSummaryModelProvider);

    if (note == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }

    final tasks = note.tasks.isEmpty ? <String>[] : note.tasks.split('\n');
    final audio = note.audioPath;

    final hasText =
        note.transcript.isNotEmpty ||
        note.summary.isNotEmpty ||
        note.tasks.isNotEmpty;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmDiscard()) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Note'),
          actions: [
            IconButton(
              tooltip: 'Share or copy note',
              icon: const Icon(Icons.share),
              onPressed: hasText
                  ? () => showShareNoteSheet(context, note)
                  : null,
            ),
            IconButton(
              tooltip: 'Delete note',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final deleted = await confirmAndDeleteNote(
                  context,
                  ref,
                  noteId,
                );
                if (deleted && context.mounted) Navigator.of(context).pop();
              },
            ),
            PopupMenuButton<SummaryModel>(
              tooltip: 'Summary model',
              icon: const Icon(Icons.auto_awesome),
              initialValue: model,
              onSelected: ref
                  .read(selectedSummaryModelProvider.notifier)
                  .select,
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
            Row(
              children: [
                const Expanded(child: _Heading('Transcript')),
                if (!_editing &&
                    note.transcript.isNotEmpty &&
                    sttStatus != TranscriptionStatus.running)
                  IconButton(
                    tooltip: 'Edit transcript',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _startEdit(note.transcript),
                  ),
              ],
            ),
            if (_editing)
              _TranscriptEditor(
                controller: _draft,
                original: _original,
                onCancel: _cancelEdit,
                onSave: () => _saveEdit(note),
              )
            else if (sttStatus == TranscriptionStatus.running)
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
            if (_summaryStale && sumStatus != SummaryStatus.running)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'You changed the transcript. The summary and tasks '
                        'below were made from the old text.',
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Wrap(
                          children: [
                            TextButton(
                              onPressed: () =>
                                  setState(() => _summaryStale = false),
                              child: const Text('Keep as is'),
                            ),
                            TextButton(
                              onPressed: () async {
                                await _summarize(
                                  context,
                                  ref,
                                  note.id,
                                  note.transcript,
                                );
                                if (mounted) {
                                  setState(() => _summaryStale = false);
                                }
                              },
                              child: const Text('Summarize again'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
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
            if (note.transcript.isNotEmpty &&
                sumStatus != SummaryStatus.running)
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

class _TranscriptEditor extends StatelessWidget {
  const _TranscriptEditor({
    required this.controller,
    required this.original,
    required this.onCancel,
    required this.onSave,
  });

  final TextEditingController controller;
  final String original;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final problem = transcriptEditProblem(
          original: original,
          text: value.text,
        );
        final canSave =
            problem == null &&
            transcriptChanged(original: original, text: value.text);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('transcript-editor'),
              controller: controller,
              autofocus: true,
              minLines: 5,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [
                LengthLimitingTextInputFormatter(kMaxTranscriptChars),
              ],
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                errorText: problem,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: onCancel, child: const Text('Cancel')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: canSave ? onSave : null,
                  child: const Text('Save'),
                ),
              ],
            ),
          ],
        );
      },
    );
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
