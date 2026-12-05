import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

enum BackupCryptoFailure {
  /// Not a backup file, or its header is damaged.
  damaged,

  /// The file is intact but the passphrase does not open it (or the body was
  /// altered: the two cannot be told apart).
  wrongPassphrase,
}

class BackupCryptoException implements Exception {
  BackupCryptoException(
    this.message, {
    this.kind = BackupCryptoFailure.damaged,
  });
  final String message;
  final BackupCryptoFailure kind;
  @override
  String toString() => message;
}

/// Argon2id cost parameters, stored in the file header so they can be raised
/// later without breaking old backups.
class KdfParams {
  const KdfParams({required this.memoryKb, required this.iterations});

  /// Memory in KiB, iterations of Argon2id. About 19 MiB and 2 passes is the
  /// OWASP minimum recommendation; the pure-Dart implementation is slower than
  /// native, so measure on a real phone before raising it.
  static const standard = KdfParams(memoryKb: 19 * 1024, iterations: 2);

  final int memoryKb;
  final int iterations;
}

// File layout:
//   magic "VNB1" (4) | memoryKb u32 | iterations u32 | salt (16) | nonce (12)
//   | ciphertext | GCM tag (16)
// The whole header (everything before the ciphertext) is authenticated as
// AES-GCM additional data, so tampering with the parameters fails decryption.
const _magic = [0x56, 0x4e, 0x42, 0x31]; // "VNB1"
const _saltLen = 16;
const _nonceLen = 12;
const _macLen = 16;
const _headerLen = 4 + 4 + 4 + _saltLen + _nonceLen;

Argon2id _kdf(KdfParams p) => Argon2id(
  memory: p.memoryKb,
  parallelism: 1,
  iterations: p.iterations,
  hashLength: 32,
);

Uint8List _u32(int v) =>
    Uint8List(4)..buffer.asByteData().setUint32(0, v, Endian.big);

/// Encrypts [plain] with a key derived from [passphrase]. Runs the slow key
/// derivation off the UI isolate.
Future<Uint8List> encryptBackup(
  List<int> plain,
  String passphrase, {
  KdfParams params = KdfParams.standard,
}) {
  return Isolate.run(() => _encrypt(plain, passphrase, params));
}

Future<Uint8List> decryptBackup(Uint8List file, String passphrase) {
  return Isolate.run(() => _decrypt(file, passphrase));
}

Future<Uint8List> _encrypt(
  List<int> plain,
  String passphrase,
  KdfParams params,
) async {
  final rng = Random.secure(); // OS CSPRNG
  final salt = List<int>.generate(_saltLen, (_) => rng.nextInt(256));
  final nonce = List<int>.generate(_nonceLen, (_) => rng.nextInt(256));
  final header = Uint8List.fromList([
    ..._magic,
    ..._u32(params.memoryKb),
    ..._u32(params.iterations),
    ...salt,
    ...nonce,
  ]);
  final key = await _kdf(params)
      .deriveKeyFromPassword(password: passphrase, nonce: salt);
  final box = await AesGcm.with256bits().encrypt(
    plain,
    secretKey: key,
    nonce: nonce,
    aad: header,
  );
  return Uint8List.fromList([...header, ...box.cipherText, ...box.mac.bytes]);
}

Future<Uint8List> _decrypt(Uint8List file, String passphrase) async {
  if (file.length < _headerLen + _macLen ||
      !_magic.indexed.every((e) => file[e.$1] == e.$2)) {
    throw BackupCryptoException('This is not a Voice Notes backup file.');
  }
  final data = file.buffer.asByteData(file.offsetInBytes, file.length);
  final params = KdfParams(
    memoryKb: data.getUint32(4, Endian.big),
    iterations: data.getUint32(8, Endian.big),
  );
  // Refuse absurd parameters from an untrusted file (memory/CPU exhaustion).
  if (params.memoryKb < 8 ||
      params.memoryKb > 256 * 1024 ||
      params.iterations < 1 ||
      params.iterations > 10) {
    throw BackupCryptoException('This backup file is damaged.');
  }
  final salt = file.sublist(12, 12 + _saltLen);
  final nonce = file.sublist(12 + _saltLen, _headerLen);
  final header = file.sublist(0, _headerLen);
  final cipherText = file.sublist(_headerLen, file.length - _macLen);
  final mac = Mac(file.sublist(file.length - _macLen));
  final key = await _kdf(params)
      .deriveKeyFromPassword(password: passphrase, nonce: salt);
  try {
    final clear = await AesGcm.with256bits().decrypt(
      SecretBox(cipherText, nonce: nonce, mac: mac),
      secretKey: key,
      aad: header,
    );
    return Uint8List.fromList(clear);
  } on SecretBoxAuthenticationError {
    throw BackupCryptoException(
      'Wrong passphrase, or the backup file is damaged.',
      kind: BackupCryptoFailure.wrongPassphrase,
    );
  }
}
