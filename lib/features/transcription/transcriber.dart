import 'package:whisper_ggml/whisper_ggml.dart';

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
/// Note: the plugin downloads the ggml model file on first use, so the very
/// first run needs a network connection and its time includes the download.
/// Audio is never sent anywhere. Explicit model download management comes
/// later; ignore the first run when benchmarking.
class WhisperTranscriber implements Transcriber {
  WhisperTranscriber({
    this.model = WhisperModel.tiny,
    this.language = 'en',
    WhisperController? controller,
  }) : _controller = controller ?? WhisperController();

  final WhisperModel model;
  final String language;
  final WhisperController _controller;

  @override
  Future<TranscriptionResult> transcribe(String audioPath) async {
    final result = await _controller.transcribe(
      model: model,
      audioPath: audioPath,
      lang: language,
    );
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
