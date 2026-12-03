import 'dart:io';

/// Duration of a 16 kHz mono 16-bit PCM WAV, computed from its file size.
///
/// Our recorder always writes this exact format (44-byte header), so size is
/// enough and we avoid parsing the file. Returns zero for files that are
/// missing or smaller than a header.
const int kWavHeaderBytes = 44;
const int kWavBytesPerSecond = 16000 * 2; // 16 kHz, 16-bit, mono

Duration wavDurationFromBytes(int fileBytes) {
  final audioBytes = fileBytes - kWavHeaderBytes;
  if (audioBytes <= 0) return Duration.zero;
  return Duration(microseconds: audioBytes * 1000000 ~/ kWavBytesPerSecond);
}

Future<Duration> wavDuration(String path) async {
  final file = File(path);
  if (!await file.exists()) return Duration.zero;
  return wavDurationFromBytes(await file.length());
}
