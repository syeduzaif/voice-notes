import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/error_card.dart';
import '../../../core/widgets/error_copy.dart';
import '../recording_controller.dart';

/// The card for a recording problem, or null when [status] is not one. The
/// microphone card is actionable in place (screens.md 11), so it is a sheet
/// rather than a snackbar.
ErrorCopy? recordingErrorCopy(RecordingStatus status) => switch (status) {
  RecordingStatus.permissionDenied => ErrorCopies.micOff,
  RecordingStatus.failed => ErrorCopies.recordingFailed,
  RecordingStatus.saveFailed => ErrorCopies.recordingNotSaved,
  _ => null,
};

/// Shows [copy] in a bottom sheet. [onRetry] runs after the sheet closes when
/// the user taps the primary action (`null`: the card has only Close).
Future<void> showRecordingErrorSheet(
  BuildContext context,
  ErrorCopy copy, {
  VoidCallback? onRetry,
}) async {
  final retry = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.md,
          0,
          AppSpace.md,
          AppSpace.md,
        ),
        child: ErrorCard.copy(
          copy,
          actions: [
            if (onRetry != null)
              TextButton(
                key: const Key('recording-error-retry'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  identical(copy, ErrorCopies.micOff)
                      ? 'Allow microphone'
                      : 'Retry',
                ),
              ),
            TextButton(
              key: const Key('recording-error-close'),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    ),
  );
  if (retry == true) onRetry?.call();
}
