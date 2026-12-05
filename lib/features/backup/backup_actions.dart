import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/log.dart';
import '../../core/widgets/error_card.dart';
import '../../core/widgets/error_copy.dart';
import 'backup_models.dart';
import 'backup_crypto.dart';
import 'backup_service.dart';
import 'merge.dart';

const int kMinPassphraseLength = 8;

/// Asks for a passphrase. With [confirm] it asks twice and enforces a minimum
/// length, since a weak passphrase is the weakest part of the encryption.
Future<String?> askPassphrase(
  BuildContext context, {
  required String title,
  required String message,
  bool confirm = false,
}) {
  final first = TextEditingController();
  final second = TextEditingController();
  String? error;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message),
            const SizedBox(height: 12),
            TextField(
              controller: first,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Passphrase'),
            ),
            if (confirm)
              TextField(
                controller: second,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Repeat passphrase',
                ),
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final v = first.text;
              if (confirm && v.length < kMinPassphraseLength) {
                setState(
                  () =>
                      error = 'Use at least $kMinPassphraseLength characters.',
                );
                return;
              }
              if (confirm && v != second.text) {
                setState(() => error = 'The passphrases do not match.');
                return;
              }
              if (v.isEmpty) {
                setState(() => error = 'Enter the passphrase.');
                return;
              }
              Navigator.pop(ctx, v);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    ),
  );
}

Future<T> _withProgress<T>(
  BuildContext context,
  String label,
  Future<T> Function() work,
) async {
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 20),
              Expanded(child: Text(label)),
            ],
          ),
        ),
      ),
    ),
  );
  try {
    return await work();
  } finally {
    if (context.mounted) Navigator.of(context).pop();
  }
}

Future<void> _message(BuildContext context, String title, String body) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

/// The card for a failed import. Fixed text only: the exception is never
/// shown (screens.md 11).
ErrorCopy backupImportErrorCopy(Object e) => switch (e) {
  BackupCryptoException(kind: BackupCryptoFailure.wrongPassphrase) =>
    ErrorCopies.backupWrongPassphrase,
  BackupCryptoException() => ErrorCopies.backupCorrupted,
  BackupVersionException() => ErrorCopies.backupTooNew,
  FormatException() => ErrorCopies.backupCorrupted,
  _ => ErrorCopies.backupImportFailed,
};

enum BackupDestination { saveToFile, share }

String _backupFileName() {
  final day = DateTime.now().toIso8601String().substring(0, 10);
  return 'voice-notes-$day.vnbackup';
}

/// Encrypts every note, then either saves the file where the user picks
/// (Downloads, Drive, ...) or opens the share sheet.
Future<void> exportBackup(
  BuildContext context,
  WidgetRef ref,
  BackupDestination destination,
) async {
  final passphrase = await askPassphrase(
    context,
    title: 'Encrypt backup',
    message:
        'Choose a passphrase. Without it the backup cannot be opened, '
        'and it cannot be recovered if you forget it.',
    confirm: true,
  );
  if (passphrase == null || !context.mounted) return;
  try {
    final sw = Stopwatch()..start();
    final bytes = await _withProgress(
      context,
      'Encrypting backup...',
      () => ref.read(backupServiceProvider).export(passphrase),
    );
    logd('backup', 'exported ${bytes.length}B in ${sw.elapsedMilliseconds}ms');
    switch (destination) {
      case BackupDestination.saveToFile:
        final saved = await FilePicker.saveFile(
          fileName: _backupFileName(),
          bytes: bytes,
          dialogTitle: 'Save backup',
        );
        logd('backup', saved == null ? 'save cancelled' : 'saved');
        if (saved != null && context.mounted) {
          await _message(
            context,
            'Backup saved',
            'Keep your passphrase safe. Without it this file cannot be opened.',
          );
        }
      case BackupDestination.share:
        final dir = await getTemporaryDirectory();
        final file = File(p.join(dir.path, _backupFileName()));
        await file.writeAsBytes(bytes, flush: true);
        await SharePlus.instance.share(
          ShareParams(files: [XFile(file.path)], text: 'Voice Notes backup'),
        );
    }
  } catch (e, st) {
    loge('backup', 'export failed', e, st);
    if (context.mounted) {
      await showErrorDialog(context, ErrorCopies.backupExportFailed);
    }
  }
}

/// Picks a backup file, decrypts it and merges it into this phone's notes.
Future<void> importBackup(BuildContext context, WidgetRef ref) async {
  final picked = await FilePicker.pickFile();
  if (picked == null || !context.mounted) return;
  while (true) {
    if (!context.mounted) return;
    final passphrase = await askPassphrase(
      context,
      title: 'Open backup',
      message: 'Enter the passphrase this backup was encrypted with.',
    );
    if (passphrase == null || !context.mounted) return;
    try {
      final bytes = await picked.readAsBytes();
      if (!context.mounted) return;
      final sw = Stopwatch()..start();
      final MergeSummary summary = await _withProgress(
        context,
        'Decrypting backup...',
        () {
          return ref.read(backupServiceProvider).import(bytes, passphrase);
        },
      );
      logd(
        'backup',
        'imported in ${sw.elapsedMilliseconds}ms '
            'added=${summary.added} updated=${summary.updated} '
            'unchanged=${summary.unchanged} keptLocal=${summary.keptLocal}',
      );
      if (!context.mounted) return;
      await _message(
        context,
        'Backup restored',
        'Added: ${summary.added}\n'
            'Updated from backup (backup was newer): ${summary.updated}\n'
            'Kept this phone\'s version (it was newer): ${summary.keptLocal}\n'
            'Already identical: ${summary.unchanged}\n\n'
            'Audio recordings are not included in backups.',
      );
      return;
    } catch (e, st) {
      loge('backup', 'import failed', e, st);
      if (!context.mounted) return;
      final copy = backupImportErrorCopy(e);
      final wrongPassphrase = identical(
        copy,
        ErrorCopies.backupWrongPassphrase,
      );
      final again = await showErrorDialog(
        context,
        copy,
        actionLabel: wrongPassphrase ? 'Try again' : 'OK',
      );
      if (!wrongPassphrase || !again || !context.mounted) return;
    }
  }
}
