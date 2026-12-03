import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/transcription/benchmarks_page.dart';
import 'package:voice_notes_local/features/transcription/wav_info.dart';

void main() {
  test('10 seconds of 16 kHz mono 16-bit audio is 320000 bytes + header', () {
    expect(
      wavDurationFromBytes(kWavHeaderBytes + 320000),
      const Duration(seconds: 10),
    );
  });

  test('files at or below the header size have zero duration', () {
    expect(wavDurationFromBytes(0), Duration.zero);
    expect(wavDurationFromBytes(kWavHeaderBytes), Duration.zero);
  });

  test('real-time factor is engine time over audio time', () {
    expect(realTimeFactor(audioMs: 10000, elapsedMs: 4000), 0.4);
    expect(realTimeFactor(audioMs: 0, elapsedMs: 100).isNaN, isTrue);
  });
}
