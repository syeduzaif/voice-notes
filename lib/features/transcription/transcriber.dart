import 'dart:io';

import 'package:whisper_ggml/whisper_ggml.dart';

import '../../core/log.dart';
import 'model_downloader.dart';

class TranscriptionResult {
  const TranscriptionResult({
    required this.text,
    required this.elapsed,
    required this.model,
  });

  final String text;

  /// Wall-clock time spent inside the engine.
  final Duration elapsed;
  final String model;
}

/// Turns a recorded WAV file into text, entirely on-device.
abstract class Transcriber {
  Future<TranscriptionResult> transcribe(String audioPath);
}

/// whisper.cpp through the `whisper_ggml` plugin.
///
/// The ggml model is downloaded once (see [ModelDownloader]) and cached, so
/// the first run needs a network connection. Audio is never sent anywhere.
class WhisperTranscriber implements Transcriber {
  WhisperTranscriber({
    this.model = WhisperModel.tiny,
    this.language = 'en',
    WhisperController? controller,
    ModelDownloader? downloader,
  }) : _controller = controller ?? WhisperController(),
       _downloader = downloader ?? ModelDownloader();

  final WhisperModel model;
  final String language;
  final WhisperController _controller;
  final ModelDownloader _downloader;

  @override
  Future<TranscriptionResult> transcribe(String audioPath) async {
    // whisper_ggml's transcribe() does NOT download the model (initModel only
    // computes the path), so fetch it ourselves. This also keeps the download
    // out of `result.time`, which the plugin starts after this point.
    final modelPath = await _controller.getPath(model);
    logd(
      'whisper',
      'transcribe model=${model.modelName} lang=$language '
          'modelFileExists=${File(modelPath).existsSync()}',
    );
    await _downloader.ensure(model.modelUri, modelPath);
    final result = await _controller.transcribe(
      model: model,
      audioPath: audioPath,
      lang: language,
    );
    logd('whisper', 'engine returned null=${result == null}');
    if (result == null) {
      throw StateError('Transcription returned no result');
    }
    return TranscriptionResult(
      text: result.transcription.text.trim(),
      elapsed: result.time,
      model: model.modelName,
    );
  }
}
