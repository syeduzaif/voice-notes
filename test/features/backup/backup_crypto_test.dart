import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/backup/backup_crypto.dart';

// Cheap parameters keep the tests fast; the format is identical.
const _fast = KdfParams(memoryKb: 64, iterations: 1);
final _plain = utf8.encode('{"hello":"wörld کل"}');

void main() {
  test('round trip returns the original bytes', () async {
    final file = await encryptBackup(_plain, 'correct horse', params: _fast);
    expect(await decryptBackup(file, 'correct horse'), _plain);
  });

  test('the file does not contain the plaintext', () async {
    final file = await encryptBackup(_plain, 'pw-12345', params: _fast);
    expect(utf8.decode(file, allowMalformed: true), isNot(contains('hello')));
  });

  test('wrong passphrase is rejected', () async {
    final file = await encryptBackup(_plain, 'right-pass', params: _fast);
    await expectLater(
      decryptBackup(file, 'wrong-pass'),
      throwsA(isA<BackupCryptoException>()),
    );
  });

  test('every encryption uses a fresh salt and nonce', () async {
    final a = await encryptBackup(_plain, 'same-pass', params: _fast);
    final b = await encryptBackup(_plain, 'same-pass', params: _fast);
    expect(a, isNot(b));
  });

  test('flipping any ciphertext byte is detected', () async {
    final file = await encryptBackup(_plain, 'pw-12345', params: _fast);
    final bad = Uint8List.fromList(file)..[file.length - 20] ^= 1;
    await expectLater(
      decryptBackup(bad, 'pw-12345'),
      throwsA(isA<BackupCryptoException>()),
    );
  });

  test('tampering with the KDF header is detected', () async {
    final file = await encryptBackup(_plain, 'pw-12345', params: _fast);
    // iterations field (bytes 8..11): 1 -> 2
    final bad = Uint8List.fromList(file)..[11] = 2;
    await expectLater(
      decryptBackup(bad, 'pw-12345'),
      throwsA(isA<BackupCryptoException>()),
    );
  });

  test('files that are not backups are rejected', () async {
    for (final junk in [
      Uint8List(0),
      Uint8List.fromList(utf8.encode('not a backup at all, just text')),
      Uint8List(200),
    ]) {
      await expectLater(
        decryptBackup(junk, 'pw-12345'),
        throwsA(isA<BackupCryptoException>()),
      );
    }
  });

  test('absurd cost parameters from an untrusted file are refused', () async {
    final file = await encryptBackup(_plain, 'pw-12345', params: _fast);
    final bad = Uint8List.fromList(file);
    bad.buffer.asByteData().setUint32(4, 4 * 1024 * 1024, Endian.big);
    await expectLater(
      decryptBackup(bad, 'pw-12345'),
      throwsA(isA<BackupCryptoException>()),
    );
  });

  test('truncated file is rejected', () async {
    final file = await encryptBackup(_plain, 'pw-12345', params: _fast);
    await expectLater(
      decryptBackup(file.sublist(0, 30), 'pw-12345'),
      throwsA(isA<BackupCryptoException>()),
    );
  });
}
