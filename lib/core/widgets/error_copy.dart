import 'package:flutter/foundation.dart' show immutable;

/// Fixed, human text for every failure the app can show (design screens.md,
/// section 11). Nothing here is built from an exception: no raw exception
/// text, no file paths, no stack traces. [id] is the stable test key suffix
/// (`error-<id>`).
@immutable
class ErrorCopy {
  const ErrorCopy({
    required this.id,
    required this.title,
    required this.message,
  });

  final String id;
  final String title;
  final String message;
}

/// "1.1 GB" / "470 MB" for the storage messages. Binary units, so the MB
/// figures match the download sizes shown on the model choice screen.
String formatSize(int bytes) {
  const mb = 1024 * 1024;
  if (bytes >= 1024 * mb) {
    return '${(bytes / (1024 * mb)).toStringAsFixed(1)} GB';
  }
  return '${(bytes / mb).round()} MB';
}

abstract final class ErrorCopies {
  static const downloadFailed = ErrorCopy(
    id: 'download-failed',
    title: 'Download did not finish',
    message: 'Check your connection and try again. The file starts over.',
  );

  static const offline = ErrorCopy(
    id: 'offline',
    title: 'You are offline',
    message:
        'Models download from huggingface.co. Connect to the internet, '
        'ideally Wi-Fi, and try again. Your notes still work.',
  );

  /// [neededBytes] is what the download still needs. [canChooseQuick] adds
  /// the smaller-model hint when the user can pick one.
  static ErrorCopy notEnoughSpace(
    int neededBytes, {
    bool canChooseQuick = false,
  }) => ErrorCopy(
    id: 'not-enough-space',
    title: 'Not enough space',
    message:
        'This needs about ${formatSize(neededBytes)} free. Delete '
        'something${canChooseQuick ? ' or choose the faster, smaller model' : ''}'
        ', then try again.',
  );

  static const micOff = ErrorCopy(
    id: 'mic-off',
    title: 'Microphone is off',
    message:
        'Voice Notes cannot record without it. Audio never leaves this '
        'device. If no permission prompt appears, open your phone\'s '
        'Settings, then Apps, Voice Notes, Permissions, and turn Microphone '
        'on.',
  );

  static const recordingFailed = ErrorCopy(
    id: 'recording-failed',
    title: 'Could not start recording',
    message: 'Another app may be using the microphone. Try again.',
  );

  static const recordingNotSaved = ErrorCopy(
    id: 'recording-not-saved',
    title: 'Could not save the recording',
    message: 'Something went wrong while saving. Your other notes are safe.',
  );

  static const transcriptionFailed = ErrorCopy(
    id: 'transcription-failed',
    title: 'Transcription failed',
    message: 'Your recording is safe. Try again, or type the text yourself.',
  );

  static const transcriptionEmpty = ErrorCopy(
    id: 'transcription-empty',
    title: 'No speech was found',
    message: 'The recording may be silent or too quiet.',
  );

  static const summaryFailed = ErrorCopy(
    id: 'summary-failed',
    title: 'The summary did not finish',
    message: 'Your transcript is untouched.',
  );

  static const notesLoadFailed = ErrorCopy(
    id: 'notes-load-failed',
    title: 'Could not load your notes',
    message: 'Your notes are not deleted.',
  );

  static const databaseOpenFailed = ErrorCopy(
    id: 'database-open-failed',
    title: 'Could not open your notes',
    message:
        'Nothing was deleted. Close the app and open it again. If it keeps '
        'happening, restore a backup file.',
  );

  static const backupWrongPassphrase = ErrorCopy(
    id: 'backup-wrong-passphrase',
    title: 'Passphrase does not match',
    message: 'Check it and try again.',
  );

  static const backupCorrupted = ErrorCopy(
    id: 'backup-corrupted',
    title: 'This backup file is damaged',
    message: 'It could not be read. Nothing was imported.',
  );

  static const backupTooNew = ErrorCopy(
    id: 'backup-too-new',
    title: 'Backup is from a newer version',
    message: 'Update Voice Notes, then import it again.',
  );

  static const backupExportFailed = ErrorCopy(
    id: 'backup-export-failed',
    title: 'Could not create the backup',
    message: 'Nothing was changed and your notes are safe. Try again.',
  );

  static const backupImportFailed = ErrorCopy(
    id: 'backup-import-failed',
    title: 'Could not import the backup',
    message: 'Nothing was imported and your notes are safe. Try again.',
  );

  static const storageReadFailed = ErrorCopy(
    id: 'storage-read-failed',
    title: 'Could not read the storage sizes',
    message: 'Your notes and files were not changed. Try again.',
  );

  static const storageDeleteFailed = ErrorCopy(
    id: 'storage-delete-failed',
    title: 'Could not delete the file',
    message: 'Nothing else was changed and your notes are safe. Try again.',
  );

  static const recordingDeleteFailed = ErrorCopy(
    id: 'recording-delete-failed',
    title: 'Could not delete the recording',
    message: 'The recording and the text are still there. Try again.',
  );

  /// Unknown failure: never shows what the exception said.
  static const generic = ErrorCopy(
    id: 'generic',
    title: 'Something went wrong',
    message: 'Please try again. Your notes are safe.',
  );
}
