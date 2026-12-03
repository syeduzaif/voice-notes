import 'dart:async';
import 'dart:io';

import 'package:llamadart/llamadart.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/log.dart';
import '../transcription/model_downloader.dart';
import 'summary_parser.dart';

/// Language models offered for on-device summarization (GGUF, 4-bit).
/// Sizes are the real Content-Length values of the files.
enum SummaryModel {
  qwen05(
    'qwen2.5-0.5b',
    'https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/'
        'qwen2.5-0.5b-instruct-q4_k_m.gguf',
    'qwen2.5-0.5b-instruct-q4_k_m.gguf',
    491400032,
  ),
  qwen15(
    'qwen2.5-1.5b',
    'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/'
        'qwen2.5-1.5b-instruct-q4_k_m.gguf',
    'qwen2.5-1.5b-instruct-q4_k_m.gguf',
    1117320736,
  );

  const SummaryModel(this.label, this.url, this.fileName, this.bytes);

  final String label;
  final String url;
  final String fileName;
  final int bytes;

  int get megabytes => (bytes / (1024 * 1024)).round();
}

class SummaryResult {
  const SummaryResult({
    required this.summary,
    required this.tasks,
    required this.elapsed,
    required this.model,
    required this.outputChars,
  });

  final String summary;
  final List<String> tasks;

  /// Generation time only; model download and load are excluded.
  final Duration elapsed;
  final String model;
  final int outputChars;
}

/// Turns a transcript into a short summary and task list, on-device.
abstract class Summarizer {
  /// True when the model file is already on the phone, so summarizing needs no
  /// download.
  Future<bool> isReady();

  Future<SummaryResult> summarize(String transcript);

  Future<void> dispose();
}

/// llama.cpp through `llamadart`, loading a local GGUF file that we download
/// and verify ourselves (see [ModelDownloader]).
class LlamaSummarizer implements Summarizer {
  LlamaSummarizer({
    this.model = SummaryModel.qwen05,
    ModelDownloader? downloader,
    Future<String> Function()? modelsDir,
  }) : _downloader = downloader ?? ModelDownloader(),
       _modelsDir = modelsDir ?? _defaultModelsDir;

  final SummaryModel model;
  final ModelDownloader _downloader;
  final Future<String> Function() _modelsDir;

  /// Transcripts are capped so prompt + reply fit the small context window.
  static const int maxTranscriptChars = 3000;
  static const int contextSize = 2048;

  Future<LlamaEngine>? _engine;

  static Future<String> _defaultModelsDir() async {
    final dir = await getApplicationSupportDirectory();
    return p.join(dir.path, 'models');
  }

  Future<String> _path() async => p.join(await _modelsDir(), model.fileName);

  @override
  Future<bool> isReady() async {
    final f = File(await _path());
    return await f.exists() && await f.length() == model.bytes;
  }

  /// One shared load for concurrent callers. A failed load clears the cache
  /// so the next call retries instead of replaying the same error forever.
  Future<LlamaEngine> _load() {
    return _engine ??= _loadFresh().onError<Object>((e, st) {
      _engine = null;
      Error.throwWithStackTrace(e, st);
    });
  }

  Future<LlamaEngine> _loadFresh() async {
    final path = await _downloader.ensure(Uri.parse(model.url), await _path());
    final sw = Stopwatch()..start();
    final engine = await LlamaEngine.load(
      LlamaModel(ModelSource.path(path)),
      params: const ModelParams(contextSize: contextSize),
    );
    logd('llm', 'loaded ${model.label} in ${sw.elapsedMilliseconds}ms');
    return engine;
  }

  static const _system =
      'You turn a voice-note transcript into a short summary and a task list. '
      'Write in the same language and script as the transcript. '
      'Do not invent facts. Reply in exactly this format:\n'
      'SUMMARY: <one or two sentences>\n'
      'TASKS:\n'
      '- <task>\n'
      'Write "- none" if the note contains no tasks.';

  @override
  Future<SummaryResult> summarize(String transcript) async {
    final engine = await _load();
    final text = transcript.length > maxTranscriptChars
        ? transcript.substring(0, maxTranscriptChars)
        : transcript;
    logd('llm', 'summarize model=${model.label} inputChars=${text.length}');
    final sw = Stopwatch()..start();
    final reply = await engine.create([
      const LlamaChatMessage.fromText(
        role: LlamaChatRole.system,
        text: _system,
      ),
      LlamaChatMessage.fromText(role: LlamaChatRole.user, text: text),
    ], params: const GenerationParams(maxTokens: 200, temp: 0.2)).text();
    sw.stop();
    final parsed = parseSummaryResponse(reply);
    logd(
      'llm',
      'done in ${sw.elapsedMilliseconds}ms outputChars=${reply.length} '
          'summaryChars=${parsed.summary.length} tasks=${parsed.tasks.length}',
    );
    return SummaryResult(
      summary: parsed.summary,
      tasks: parsed.tasks,
      elapsed: sw.elapsed,
      model: model.label,
      outputChars: reply.length,
    );
  }

  @override
  Future<void> dispose() async {
    final pending = _engine;
    _engine = null;
    if (pending != null) {
      try {
        await (await pending).dispose();
      } catch (_) {}
    }
  }
}
