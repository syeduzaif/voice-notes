import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Records audio to a file. Kept behind an interface so the controller can be
/// tested without a microphone.
abstract class RecorderService {
  Future<bool> hasPermission();

  /// Starts recording and returns the file path being written.
  Future<String> start();

  /// Stops recording and returns the finished file path, or null if nothing
  /// was recorded.
  Future<String?> stop();

  Future<void> dispose();
}

/// 16 kHz mono WAV: the input format speech models such as whisper expect, so
/// no resampling step is needed before transcription.
class DeviceRecorderService implements RecorderService {
  final AudioRecorder _recorder = AudioRecorder();

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<String> start() async {
    final dir = await getApplicationDocumentsDirectory();
    final audioDir = Directory(p.join(dir.path, 'audio'));
    await audioDir.create(recursive: true);
    final path = p.join(
      audioDir.path,
      'note_${DateTime.now().millisecondsSinceEpoch}.wav',
    );
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
      ),
      path: path,
    );
    return path;
  }

  @override
  Future<String?> stop() => _recorder.stop();

  @override
  Future<void> dispose() => _recorder.dispose();
}

abstract class PlayerService {
  Future<void> play(String path);
  Future<void> stop();

  /// Emits when playback finishes on its own.
  Stream<void> get onComplete;
  Future<void> dispose();
}

class DevicePlayerService implements PlayerService {
  final AudioPlayer _player = AudioPlayer();

  @override
  Future<void> play(String path) => _player.play(DeviceFileSource(path));

  @override
  Future<void> stop() => _player.stop();

  @override
  Stream<void> get onComplete => _player.onPlayerComplete;

  @override
  Future<void> dispose() => _player.dispose();
}
