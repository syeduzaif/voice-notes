import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/log.dart';
import '../note_format.dart';
import '../note_share.dart';
import '../note_sharing.dart';

/// Lets the user choose what goes into the text, then copy it or share it.
/// Nothing leaves the phone until they pick a target in the system share sheet.
Future<void> showShareNoteSheet(BuildContext context, Note note) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ShareNoteSheet(note: note),
  );
}

class _ShareNoteSheet extends ConsumerStatefulWidget {
  const _ShareNoteSheet({required this.note});
  final Note note;

  @override
  ConsumerState<_ShareNoteSheet> createState() => _ShareNoteSheetState();
}

class _ShareNoteSheetState extends ConsumerState<_ShareNoteSheet> {
  var _include = const ShareSections();

  String _text() {
    final n = widget.note;
    return noteShareText(
      title: n.title,
      summary: n.summary,
      tasks: n.tasks,
      transcript: n.transcript,
      createdAt: n.createdAt,
      now: DateTime.now(),
      include: _include,
    );
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    await Clipboard.setData(ClipboardData(text: _text()));
    nav.pop();
    messenger.showSnackBar(const SnackBar(content: Text('Copied')));
  }

  Future<void> _share() async {
    final n = widget.note;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(textSharerProvider)(
        _text(),
        subject: noteTitle(
          title: n.title,
          summary: n.summary,
          transcript: n.transcript,
        ),
      );
      if (nav.mounted) nav.pop();
    } catch (e, st) {
      loge('share', 'share failed', e, st);
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the share sheet')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.note;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Share or copy this note',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            const Text(
              'Choose what to include. The title and date always are.',
            ),
            if (n.summary.trim().isNotEmpty)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Summary'),
                value: _include.summary,
                onChanged: (v) =>
                    setState(() => _include = _include.copyWith(summary: v)),
              ),
            if (n.tasks.trim().isNotEmpty)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tasks'),
                value: _include.tasks,
                onChanged: (v) =>
                    setState(() => _include = _include.copyWith(tasks: v)),
              ),
            if (n.transcript.trim().isNotEmpty)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Transcript'),
                value: _include.transcript,
                onChanged: (v) =>
                    setState(() => _include = _include.copyWith(transcript: v)),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy'),
                    onPressed: _include.any ? _copy : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.share),
                    label: const Text('Share'),
                    onPressed: _include.any ? _share : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
