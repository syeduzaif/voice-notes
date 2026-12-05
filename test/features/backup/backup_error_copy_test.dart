import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/widgets/error_copy.dart';
import 'package:voice_notes_local/features/backup/backup_actions.dart';
import 'package:voice_notes_local/features/backup/backup_crypto.dart';
import 'package:voice_notes_local/features/backup/backup_models.dart';

void main() {
  test('wrong passphrase maps to its own card', () {
    expect(
      backupImportErrorCopy(
        BackupCryptoException('x', kind: BackupCryptoFailure.wrongPassphrase),
      ),
      same(ErrorCopies.backupWrongPassphrase),
    );
  });

  test('a damaged or foreign file maps to the damaged card', () {
    expect(
      backupImportErrorCopy(BackupCryptoException('not a backup')),
      same(ErrorCopies.backupCorrupted),
    );
    expect(
      backupImportErrorCopy(const FormatException('bad "title" at /data/x')),
      same(ErrorCopies.backupCorrupted),
    );
  });

  test('a newer backup version maps to the too-new card', () {
    expect(
      backupImportErrorCopy(const BackupVersionException('version 9')),
      same(ErrorCopies.backupTooNew),
    );
  });

  test('anything else is the import failure card, never its text', () {
    final c = backupImportErrorCopy(StateError('/private/var/secret/path'));
    expect(c, same(ErrorCopies.backupImportFailed));
    expect('${c.title}${c.message}', isNot(contains('/private')));
  });

  test(
    'a real decrypt with the wrong passphrase raises the right kind',
    () async {
      final bytes = await encryptBackup(
        [1, 2, 3],
        'right passphrase',
        params: const KdfParams(memoryKb: 64, iterations: 1),
      );
      await expectLater(
        decryptBackup(bytes, 'wrong passphrase'),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.kind,
            'kind',
            BackupCryptoFailure.wrongPassphrase,
          ),
        ),
      );
      await expectLater(
        decryptBackup(Uint8List(100), 'whatever'),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.kind,
            'kind',
            BackupCryptoFailure.damaged,
          ),
        ),
      );
    },
  );
  test('a payload from another version raises the version exception', () {
    expect(
      () => BackupPayload.fromBytes(
        utf8.encode('{"version": 99, "exportedAt": "x", "notes": []}'),
      ),
      throwsA(isA<BackupVersionException>()),
    );
  });
}
