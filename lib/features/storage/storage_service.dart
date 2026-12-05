import 'dart:io';

import 'package:flutter/foundation.dart' show immutable;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import '../first_run/first_run_controller.dart';
import '../summarization/summarizer.dart';
import '../transcription/model_downloader.dart';
import '../transcription/transcription_controller.dart';

/// The app's own folders that hold user data besides the model folders. Behind
/// an interface so tests use a temp folder. Nothing outside these folders and
/// the model folders is ever measured or deleted.
abstract class StorageLocations {
  /// Where recordings are written (`<documents>/audio`).
  Future<String> audioDir();

  /// Where the database file lives (`<documents>`).
  Future<String> databaseDir();
}

class DeviceStorageLocations implements StorageLocations {
  @override
  Future<String> audioDir() async =>
      p.join((await getApplicationDocumentsDirectory()).path, 'audio');

  @override
  Future<String> databaseDir() async =>
      (await getApplicationDocumentsDirectory()).path;
}

/// One model file the app can download. [id] is stable (`speech-tiny`,
/// `summary-qwen15`) and is what delete is keyed on, never a path.
@immutable
class ModelFile {
  const ModelFile({
    required this.id,
    required this.label,
    required this.expectedBytes,
    required this.bytes,
    required this.present,
    required this.isSpeech,
  });

  final String id;
  final String label;

  /// Declared download size; null for the speech model (size unverified).
  final int? expectedBytes;

  /// Size on disk; 0 when [present] is false.
  final int bytes;
  final bool present;
  final bool isSpeech;
}

@immutable
class StorageReport {
  const StorageReport({
    required this.models,
    required this.partialBytes,
    required this.recordingsBytes,
    required this.databaseBytes,
    required this.noteCount,
    required this.audioNoteCount,
  });

  final List<ModelFile> models;

  /// Leftover `.part` files of unfinished downloads.
  final int partialBytes;
  final int recordingsBytes;
  final int databaseBytes;
  final int noteCount;
  final int audioNoteCount;

  int get modelsBytes =>
      models.fold(0, (sum, m) => sum + m.bytes) + partialBytes;
  int get totalBytes => modelsBytes + recordingsBytes + databaseBytes;
}

/// Measures and deletes the app's own files with `dart:io` only.
///
/// Safety rules, all tested: models are deleted by id and only at the paths
/// the model store reports; a recording is deleted only when it lies inside
/// the audio folder; the database file is never touched here.
class StorageService {
  StorageService({
    required this.store,
    required this.locations,
    this.speechModels = spikeModels,
  });

  final ModelStore store;
  final StorageLocations locations;
  final List<WhisperModel> speechModels;

  static String speechId(WhisperModel m) => 'speech-${m.modelName}';
  static String summaryId(SummaryModel m) => 'summary-${m.name}';

  /// Reads every size. [selectedSpeech] is always listed (even when missing);
  /// other speech models are listed only when their file exists. Counts come
  /// from the database and are passed in.
  Future<StorageReport> scan({
    required WhisperModel selectedSpeech,
    required int noteCount,
    required int audioNoteCount,
  }) async {
    final models = <ModelFile>[];
    final dirs = <String>{};

    for (final m in speechModels) {
      final path = await store.speechPath(m);
      dirs.add(p.dirname(path));
      final size = await _fileSize(path);
      if (size == null && m != selectedSpeech) continue;
      models.add(
        ModelFile(
          id: speechId(m),
          label: m == selectedSpeech
              ? 'Speech model'
              : 'Speech model (${m.modelName})',
          expectedBytes: null,
          bytes: size ?? 0,
          present: size != null,
          isSpeech: true,
        ),
      );
    }
    for (final m in SummaryModel.values) {
      final path = await store.summaryPath(m);
      dirs.add(p.dirname(path));
      final size = await _fileSize(path);
      models.add(
        ModelFile(
          id: summaryId(m),
          label: _summaryLabel(m),
          expectedBytes: m.bytes,
          bytes: size ?? 0,
          present: size != null,
          isSpeech: false,
        ),
      );
    }

    var partial = 0;
    for (final d in dirs) {
      for (final f in await _files(d)) {
        if (f.path.endsWith('.part')) partial += await _fileSize(f.path) ?? 0;
      }
    }

    var recordings = 0;
    for (final f in await _files(await locations.audioDir())) {
      recordings += await _fileSize(f.path) ?? 0;
    }

    final dbDir = await locations.databaseDir();
    var database = 0;
    for (final name in const [
      'voice_notes.sqlite',
      'voice_notes.sqlite-wal',
      'voice_notes.sqlite-shm',
      'voice_notes.sqlite-journal',
    ]) {
      database += await _fileSize(p.join(dbDir, name)) ?? 0;
    }

    return StorageReport(
      models: models,
      partialBytes: partial,
      recordingsBytes: recordings,
      databaseBytes: database,
      noteCount: noteCount,
      audioNoteCount: audioNoteCount,
    );
  }

  static String _summaryLabel(SummaryModel m) => switch (m) {
    SummaryModel.qwen05 => 'Summary: Quick',
    SummaryModel.qwen15 => 'Summary: Better',
  };

  /// Deletes one downloaded model. Throws [ArgumentError] for an unknown id and
  /// lets file-system errors through for the caller to show as fixed text.
  /// A missing file is not an error.
  Future<void> deleteModel(String id) async {
    final path = await _pathFor(id);
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  Future<String> _pathFor(String id) async {
    for (final m in speechModels) {
      if (speechId(m) == id) return store.speechPath(m);
    }
    for (final m in SummaryModel.values) {
      if (summaryId(m) == id) return store.summaryPath(m);
    }
    throw ArgumentError.value(id, 'id', 'unknown model');
  }

  /// Removes leftover `.part` files in the model folders (never a finished
  /// model, never a file a running download writes). Returns how many.
  Future<int> removePartials() async {
    final dirs = <String>{};
    for (final m in speechModels) {
      dirs.add(p.dirname(await store.speechPath(m)));
    }
    for (final m in SummaryModel.values) {
      dirs.add(p.dirname(await store.summaryPath(m)));
    }
    return ModelDownloader.removeStaleParts(dirs);
  }

  /// Size of a recording, or null when the file is not there.
  Future<int?> recordingSize(String path) => _fileSize(path);

  /// Deletes a recording file. Only a file inside the audio folder is ever
  /// removed (returns false and does nothing otherwise); a file that is
  /// already gone counts as deleted. File-system errors are thrown.
  Future<bool> deleteRecording(String path) async {
    final audioDir = await locations.audioDir();
    if (!p.isWithin(audioDir, p.normalize(path))) return false;
    final file = File(path);
    if (await file.exists()) await file.delete();
    return true;
  }

  /// Null when the file does not exist or cannot be read.
  static Future<int?> _fileSize(String path) async {
    try {
      final f = File(path);
      return await f.exists() ? await f.length() : null;
    } catch (_) {
      return null;
    }
  }

  /// Files directly inside [dir] (no links, no sub-folders); empty when the
  /// folder is missing.
  static Future<List<File>> _files(String dir) async {
    try {
      final d = Directory(dir);
      if (!await d.exists()) return const [];
      return [
        await for (final e in d.list(followLinks: false))
          if (e is File) e,
      ];
    } catch (_) {
      return const [];
    }
  }
}
