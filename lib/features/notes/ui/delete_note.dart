import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../note_deletion.dart';

/// Asks first, then deletes. Returns true when the note was deleted.
Future<bool> confirmAndDeleteNote(
  BuildContext context,
  WidgetRef ref,
  int noteId,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete this note?'),
      content: const Text(
        'The text and the recording are erased from this phone and cannot '
        'be recovered. A backup file you saved earlier is not changed, but '
        'importing it on this phone will not bring this note back.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(ctx).colorScheme.error,
            foregroundColor: Theme.of(ctx).colorScheme.onError,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  await ref.read(noteDeletionProvider).delete(noteId);
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Note deleted')));
  }
  return true;
}
