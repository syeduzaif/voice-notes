import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/text_direction.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_card.dart';
import '../../../core/widgets/error_copy.dart';
import '../../../core/widgets/on_device_cue.dart';
import '../../recording/playback_controller.dart';
import '../../recording/recording_controller.dart';
import '../../recording/ui/recording_error_sheet.dart';
import '../../recording/ui/recording_panel.dart';
import '../../settings/ui/settings_page.dart';
import '../../transcription/transcription_controller.dart';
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
    final query = ref.watch(searchQueryProvider);
    final recording = status == RecordingStatus.recording;

    void toggleRecording() =>
        ref.read(recordingControllerProvider.notifier).toggle();

    ref.listen(recordingControllerProvider, (_, next) {
      final copy = recordingErrorCopy(next);
      if (copy == null) return;
      showRecordingErrorSheet(
        context,
        copy,
        // A failed save cannot be retried by recording again.
        onRetry: next == RecordingStatus.saveFailed ? null : toggleRecording,
      );
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Voice Notes'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSpace.maxReadingWidth),
          child: notes.when(
            data: (items) => _NotesList(items: items, query: query),
            loading: () => Center(
              child: Semantics(
                label: 'Loading notes',
                child: const CircularProgressIndicator(),
              ),
            ),
            error: (_, _) => Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: ErrorCard.copy(
                ErrorCopies.notesLoadFailed,
                actions: [
                  TextButton(
                    onPressed: () => ref.invalidate(notesProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomSheet: recording ? RecordingPanel(onStop: toggleRecording) : null,
      floatingActionButton: recording
          ? null
          // Text scale 1.5 or more: compact icon-only FAB (design spec).
          : MediaQuery.textScalerOf(context).scale(14) >= 21
          ? FloatingActionButton(
              tooltip: 'Record',
              onPressed: toggleRecording,
              child: const Icon(Icons.mic),
            )
          : FloatingActionButton.extended(
              onPressed: toggleRecording,
              icon: const Icon(Icons.mic),
              label: const Text('Record'),
            ),
    );
  }
}

class _NotesList extends ConsumerWidget {
  const _NotesList({required this.items, required this.query});

  final List<Note> items;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final searching = query.trim().isNotEmpty;
    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: _SearchField()),
        if (items.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: searching
                ? EmptyState(
                    key: const Key('empty-search'),
                    icon: Icons.search_off,
                    headline: 'No notes match',
                    body: 'No results for "${_clip(query.trim(), 40)}"',
                    action: TextButton(
                      onPressed: () =>
                          ref.read(searchQueryProvider.notifier).set(''),
                      child: const Text('Clear search'),
                    ),
                  )
                : EmptyState(
                    key: const Key('empty-notes'),
                    icon: Icons.mic,
                    headline: 'No notes yet',
                    body:
                        'Tap Record, say what is on your mind, and it turns '
                        'into text on this phone.',
                    action: FilledButton(
                      onPressed: () => ref
                          .read(recordingControllerProvider.notifier)
                          .toggle(),
                      child: const Text('Record'),
                    ),
                  ),
          )
        else ...[
          SliverList.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpace.xs),
            itemBuilder: (_, i) => _NoteRow(note: items[i]),
          ),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpace.md,
                AppSpace.md,
                AppSpace.md,
                AppSpace.fabClearance,
              ),
              child: Center(
                child: OnDeviceCue(text: 'All notes stay on this device'),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

final _trailing = RegExp(r'[\s.!?\u2026]+$');

bool _sameAsTitle(String title, String preview) =>
    preview.isNotEmpty &&
    title.replaceAll(_trailing, '').toLowerCase() ==
        preview.replaceAll(_trailing, '').toLowerCase();

String _clip(String s, int max) =>
    s.length <= max ? s : '${s.substring(0, max)}...';

class _SearchField extends ConsumerStatefulWidget {
  const _SearchField();

  @override
  ConsumerState<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends ConsumerState<_SearchField> {
  late final TextEditingController _controller = TextEditingController(
    text: ref.read(searchQueryProvider),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    OutlineInputBorder pill(BorderSide side) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.sheet),
      borderSide: side,
    );
    // Keep the field in step when the query is cleared elsewhere
    // (the "Clear search" button).
    ref.listen(searchQueryProvider, (_, q) {
      if (_controller.text != q) _controller.text = q;
    });
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.pageGutter,
        AppSpace.xxs,
        AppSpace.pageGutter,
        AppSpace.sm,
      ),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _controller,
        builder: (context, value, _) => Semantics(
          // An empty field's hint is not always read by screen readers, so
          // name the field explicitly.
          label: 'Search notes',
          child: TextField(
            key: const Key('search-field'),
            controller: _controller,
            textInputAction: TextInputAction.search,
            onChanged: ref.read(searchQueryProvider.notifier).set,
            decoration: InputDecoration(
              hintText: 'Search notes',
              filled: true,
              fillColor: cs.surfaceContainerHigh,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: value.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _controller.clear();
                        ref.read(searchQueryProvider.notifier).set('');
                      },
                    ),
              border: pill(BorderSide.none),
              enabledBorder: pill(BorderSide.none),
              focusedBorder: pill(BorderSide(color: cs.primary, width: 2)),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteRow extends ConsumerWidget {
  const _NoteRow({required this.note});

  final Note note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final job = ref.watch(
      transcriptionControllerProvider.select((m) => m[note.id]),
    );
    final playing = ref.watch(playbackControllerProvider);
    final path = note.audioPath;
    final title = noteTitle(
      title: note.title,
      summary: note.summary,
      transcript: note.transcript,
    );
    final rawPreview = note.summary.isNotEmpty ? note.summary : note.transcript;
    // The title is derived from the same text; do not say it twice.
    final preview = _sameAsTitle(title, rawPreview) ? '' : rawPreview;
    void delete() => confirmAndDeleteNote(context, ref, note.id);

    Widget status;
    if (job == TranscriptionStatus.running) {
      status = Row(
        children: [
          SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: cs.primary),
          ),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(
              'Transcribing on this device...',
              style: theme.textTheme.bodyMedium?.copyWith(color: cs.primary),
            ),
          ),
        ],
      );
    } else if (job == TranscriptionStatus.failed ||
        job == TranscriptionStatus.empty) {
      status = Row(
        children: [
          Icon(Icons.error_outline, size: 16, color: cs.error),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(
              job == TranscriptionStatus.failed
                  ? 'Transcription failed. Open the note to retry.'
                  : 'No speech was found. Open the note to try again.',
              style: theme.textTheme.bodyMedium?.copyWith(color: cs.error),
            ),
          ),
        ],
      );
    } else if (preview.isNotEmpty) {
      status = Text(
        preview,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textDirection: contentDirection(preview),
        style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
      );
    } else {
      status = const SizedBox.shrink();
    }

    return Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Delete note'): delete,
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: AppSpace.pageGutter),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onLongPress: delete,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => NoteDetailPage(noteId: note.id),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: contentDirection(title),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: cs.onSurface,
                          ),
                        ),
                        Text(
                          friendlyDate(note.createdAt, now: DateTime.now()),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        if (job != null || preview.isNotEmpty) ...[
                          const SizedBox(height: AppSpace.xxs),
                          status,
                        ],
                      ],
                    ),
                  ),
                  if (path != null)
                    IconButton(
                      tooltip: playing == path
                          ? 'Stop playback'
                          : 'Play recording: $title',
                      icon: Icon(
                        playing == path ? Icons.stop : Icons.play_arrow,
                      ),
                      onPressed: () => ref
                          .read(playbackControllerProvider.notifier)
                          .toggle(path),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
