import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/log.dart';
import '../../../core/widgets/error_card.dart';
import '../../../core/widgets/error_copy.dart';
import '../storage_format.dart';
import '../storage_providers.dart';

/// Asks first, then erases the recording and keeps the text (D-014). Returns
/// true when the recording was deleted. A failure shows fixed text only.
Future<bool> confirmAndDeleteRecording(
  BuildContext context,
  WidgetRef ref,
  int noteId,
) async {
  final deletion = ref.read(recordingDeletionProvider);
  final size = await deletion.sizeFor(noteId);
  if (size == null || !context.mounted) return false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete the recording?'),
      content: Text(
        'The text stays. The audio (${formatBytes(size)}) is erased and '
        'cannot be recovered.',
      ),
      actions: [
        TextButton(
          key: const Key('delete-recording-cancel'),
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('delete-recording-confirm'),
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
  try {
    await deletion.delete(noteId);
  } catch (e, st) {
    loge('storage', 'could not delete a recording', e, st);
    if (context.mounted) {
      await showErrorDialog(context, ErrorCopies.recordingDeleteFailed);
    }
    return false;
  }
  ref.invalidate(storageReportProvider);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Recording deleted. The text is kept.')),
    );
  }
  return true;
}
