import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/text_direction.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/error_card.dart';
import '../../../core/widgets/error_copy.dart';
import '../../../core/widgets/on_device_cue.dart';
import '../../summarization/summarization_controller.dart';
import '../../transcription/transcription_controller.dart';
import '../data/notes_repository.dart' show TaskTickResult;
import '../note_format.dart';
import '../notes_providers.dart';
import '../task_list.dart';
import '../title_edit.dart';
import '../transcript_edit.dart';
import '../../storage/ui/delete_recording.dart';
import 'delete_note.dart';
import 'note_detail_widgets.dart';
import 'rename_note_dialog.dart';
import 'share_note_sheet.dart';

class NoteDetailPage extends ConsumerStatefulWidget {
  const NoteDetailPage({required this.noteId, super.key});

  final int noteId;

  @override
  ConsumerState<NoteDetailPage> createState() => _NoteDetailPageState();
}

class _NoteDetailPageState extends ConsumerState<NoteDetailPage> {
  final _draft = TextEditingController();
  final _transcriptKey = GlobalKey();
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
    // The transcript card sits below the summary; bring the editor and its
    // Save button into view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _transcriptKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, duration: Duration.zero);
      }
    });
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
    switch (decideTranscriptSave(original: _original, text: _draft.text)) {
      case TranscriptSaveRefused(:final message):
        messenger.showSnackBar(SnackBar(content: Text(message)));
        return;
      case TranscriptSaveUnchanged():
        setState(() => _editing = false);
        return;
      case TranscriptSaveWrite():
        break;
    }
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

  Future<void> _rename(Note note) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = await showRenameNoteDialog(context, note.title);
    if (text == null || !mounted) return;
    // Unchanged (or clearing an already derived title) writes nothing.
    if (!titleChanged(stored: note.title, text: text)) return;
    final saved = await ref
        .read(notesRepositoryProvider)
        .renameNote(noteId, text);
    if (!saved && mounted) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not rename. The note was deleted.'),
        ),
      );
    }
  }

  Future<void> _toggleTask(Note note, int index, bool done) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await ref
        .read(notesRepositoryProvider)
        .setTaskDone(noteId, index, done, expected: note.tasks);
    // The note stream already shows whatever is stored now; on a conflict
    // (a new summary arrived) tell the user why the tick did not stick.
    if (result == TaskTickResult.conflict && mounted) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('The tasks changed. Tick the task again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final note = ref.watch(noteProvider(noteId)).value;
    final sumStatus = ref.watch(summarizationControllerProvider)[noteId];
    final sttStatus = ref.watch(transcriptionControllerProvider)[noteId];

    if (note == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }

    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tasks = parseTasks(note.tasks);
    final audio = note.audioPath;
    final title = noteTitle(
      title: note.title,
      summary: note.summary,
      transcript: note.transcript,
      maxChars: 140,
    );

    final hasText =
        note.transcript.isNotEmpty ||
        note.summary.isNotEmpty ||
        note.tasks.isNotEmpty;
    final summarizing = sumStatus == SummaryStatus.running;
    final transcribing = sttStatus == TranscriptionStatus.running;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmDiscard()) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          actions: [
            IconButton(
              tooltip: 'Share or copy note',
              icon: const Icon(Icons.share),
              onPressed: hasText
                  ? () => showShareNoteSheet(context, note)
                  : null,
            ),
            if (audio != null)
              PopupMenuButton<String>(
                key: const Key('note-menu'),
                tooltip: 'More options',
                onSelected: (_) =>
                    confirmAndDeleteRecording(context, ref, noteId),
                itemBuilder: (_) => [
                  PopupMenuItem<String>(
                    key: const Key('delete-recording'),
                    value: 'delete-recording',
                    // Nothing would be left to keep without a transcript, and
                    // the recording is in use while it is transcribed.
                    enabled: note.transcript.isNotEmpty && !transcribing,
                    child: const Text('Delete recording only'),
                  ),
                ],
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
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpace.maxReadingWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.pageGutter,
                AppSpace.xxs,
                AppSpace.pageGutter,
                AppSpace.fabClearance,
              ),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpace.xs),
                        child: Text(
                          title,
                          key: const Key('note-title'),
                          textDirection: contentDirection(title),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('rename-title'),
                      tooltip: 'Rename note',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _rename(note),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xxs),
                Text(
                  friendlyDate(note.createdAt, now: DateTime.now()),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                if (audio != null) ...[
                  const SizedBox(height: AppSpace.md),
                  AudioBar(path: audio),
                ],
                const SizedBox(height: AppSpace.md),
                SectionCard(
                  heading: 'Summary',
                  // The cue claims a summary exists; hide it until one does.
                  badge: note.summary.isNotEmpty || summarizing
                      ? const OnDeviceCue(text: 'Summarized on this device')
                      : null,
                  child: _summaryBody(note, sumStatus, summarizing),
                ),
                if (tasks.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.md),
                  SectionCard(
                    heading: 'Tasks',
                    badge: Text(
                      '${doneCount(tasks)} of ${tasks.length} done',
                      key: const Key('tasks-counter'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < tasks.length; i++)
                          TaskRow(
                            key: Key('task-$i'),
                            task: tasks[i],
                            onChanged: (v) => _toggleTask(note, i, v),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpace.md),
                SectionCard(
                  key: _transcriptKey,
                  heading: 'Transcript',
                  badge: hasArabicScript(note.transcript)
                      ? const ExperimentalBadge()
                      : null,
                  trailing:
                      !_editing && note.transcript.isNotEmpty && !transcribing
                      ? IconButton(
                          tooltip: 'Edit transcript',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _startEdit(note.transcript),
                        )
                      : null,
                  child: _transcriptBody(note, audio, sttStatus),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _summaryBody(Note note, SummaryStatus? sumStatus, bool summarizing) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final hasTranscript = note.transcript.isNotEmpty;
    final failed = sumStatus == SummaryStatus.failed;
    final label = failed
        ? 'Retry summary'
        : note.summary.isEmpty
        ? 'Summarize'
        : 'Summarize again';
    Future<SummaryOutcome?> run() => _summarize(context, ref, note);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_summaryStale && !summarizing)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: Card(
              color: cs.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'You changed the transcript. The summary and tasks '
                      'below were made from the old text.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: cs.onTertiaryContainer,
                      ),
                    ),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: AppSpace.xs,
                      children: [
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: cs.onTertiaryContainer,
                          ),
                          onPressed: () =>
                              setState(() => _summaryStale = false),
                          child: const Text('Keep as is'),
                        ),
                        FilledButton.tonal(
                          onPressed: () async {
                            final outcome = await run();
                            // Keep the banner when the new summary was not
                            // stored, so the prompt is not lost.
                            if (mounted && outcome == SummaryOutcome.saved) {
                              setState(() => _summaryStale = false);
                            }
                          },
                          child: const Text('Summarize again'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (sumStatus == SummaryStatus.dropped && !summarizing)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: Text(
              'The note changed while summarizing, so the new summary was '
              'not saved. Summarize again to retry.',
              key: const Key('summary-dropped-hint'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        if (summarizing)
          const ProgressLine('Summarizing on this device...')
        else if (note.summary.isNotEmpty)
          BodyText(note.summary)
        else if (!failed)
          Text(
            'No summary yet.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        if (failed && !summarizing) ...[
          const SizedBox(height: AppSpace.sm),
          ErrorCard.copy(
            ErrorCopies.summaryFailed,
            actions: [
              TextButton(
                key: const Key('summary-retry'),
                onPressed: () => run(),
                child: Text(label),
              ),
            ],
          ),
        ] else if (hasTranscript && !summarizing && !_summaryStale) ...[
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.tonalIcon(
              icon: const Icon(Icons.auto_awesome),
              onPressed: () => run(),
              label: Text(label),
            ),
          ),
        ],
      ],
    );
  }

  Widget _transcriptBody(
    Note note,
    String? audio,
    TranscriptionStatus? sttStatus,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    if (_editing) {
      return TranscriptEditor(
        controller: _draft,
        original: _original,
        onCancel: _cancelEdit,
        onSave: () => _saveEdit(note),
      );
    }
    if (sttStatus == TranscriptionStatus.running) {
      return const ProgressLine('Transcribing on this device...');
    }
    if (note.transcript.isNotEmpty) return BodyText(note.transcript);
    final failed = sttStatus == TranscriptionStatus.failed;
    final empty = sttStatus == TranscriptionStatus.empty;
    if ((failed || empty) && audio != null) {
      return ErrorCard.copy(
        failed
            ? ErrorCopies.transcriptionFailed
            : ErrorCopies.transcriptionEmpty,
        actions: [
          TextButton(
            key: const Key('transcription-retry'),
            onPressed: () => ref
                .read(transcriptionControllerProvider.notifier)
                .transcribe(note.id, audio),
            child: Text(failed ? 'Retry' : 'Try again'),
          ),
          TextButton(
            key: const Key('transcription-type-it'),
            onPressed: () => _startEdit(''),
            child: const Text('Type it yourself'),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'No transcript yet.',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
        if (audio != null) ...[
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.tonal(
              onPressed: () => ref
                  .read(transcriptionControllerProvider.notifier)
                  .transcribe(note.id, audio),
              child: const Text('Transcribe'),
            ),
          ),
        ],
      ],
    );
  }

  /// Null when the user declined the download.
  Future<SummaryOutcome?> _summarize(
    BuildContext context,
    WidgetRef ref,
    Note note,
  ) async {
    final id = note.id;
    final transcript = note.transcript;
    final summarizer = ref.read(summarizerProvider);
    final model = ref.read(selectedSummaryModelProvider);
    // A new summary replaces the tasks, so ticks are lost (D-013): ask first.
    if (note.summary.isNotEmpty && doneCount(parseTasks(note.tasks)) > 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Summarize again?'),
          content: const Text(
            'This replaces the summary and clears ticked tasks.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Summarize'),
            ),
          ],
        ),
      );
      if (ok != true) return null;
      if (!context.mounted) return null;
    }
    if (!await summarizer.isReady()) {
      if (!context.mounted) return null;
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
      if (ok != true) return null;
    }
    final outcome = await ref
        .read(summarizationControllerProvider.notifier)
        .summarize(id, transcript);
    // A dropped result shows the persistent hint in the summary section.
    return outcome;
  }
}
