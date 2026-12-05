import 'dart:async';
import 'dart:io';

import 'package:voice_notes_local/features/first_run/first_run_controller.dart';
import 'package:voice_notes_local/features/recording/audio_services.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';
import 'package:voice_notes_local/features/transcription/model_downloader.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

/// Records what was requested; each call runs [script] (default: succeed).
class FakeDownloader extends ModelDownloader {
  final requests = <Uri>[];
  final expectedBytes = <int?>[];

  /// Called for every request; throw to fail, or await a gate to hold it.
  Future<void> Function(Uri uri, DownloadProgress? onProgress)? script;

  /// Create a file of exactly `expectedBytes` at the destination on success.
  bool writeFiles = false;

  @override
  Future<String> ensure(
    Uri uri,
    String destPath, {
    int? expectedBytes,
    DownloadProgress? onProgress,
    DownloadCancelToken? cancel,
  }) async {
    requests.add(uri);
    this.expectedBytes.add(expectedBytes);
    onProgress?.call(0, expectedBytes ?? 1000);
    await script?.call(uri, onProgress);
    if (cancel?.isCancelled ?? false) throw ModelDownloadCancelled();
    onProgress?.call(expectedBytes ?? 1000, expectedBytes ?? 1000);
    if (writeFiles && expectedBytes != null) {
      final f = File(destPath);
      await f.parent.create(recursive: true);
      final raf = await f.open(mode: FileMode.write);
      await raf.truncate(expectedBytes);
      await raf.close();
    }
    return destPath;
  }
}

class FakeStore implements ModelStore {
  FakeStore(this.dir);
  final String dir;

  @override
  Future<String> summaryPath(SummaryModel model) async =>
      '$dir/${model.fileName}';

  @override
  Future<String> speechPath(WhisperModel model) async =>
      '$dir/ggml-${model.modelName}.bin';
}

/// Records the order of calls so tests can prove the rationale came first.
class FakeRecorder implements RecorderService {
  FakeRecorder({this.permitted = true, List<String>? log})
    : log = log ?? <String>[];

  final bool permitted;
  final List<String> log;

  @override
  Future<bool> hasPermission() async {
    log.add('permission requested');
    return permitted;
  }

  @override
  Future<String> start() async => '/tmp/a.wav';

  @override
  Future<String?> stop() async => null;

  @override
  Future<void> dispose() async {}
}

/// Free space is whatever the test says; null means "cannot be read".
class FakeStorage implements StorageProbe {
  FakeStorage([this.free]);
  int? free;
  final paths = <String>[];

  @override
  Future<int?> freeBytes(String path) async {
    paths.add(path);
    return free;
  }
}
