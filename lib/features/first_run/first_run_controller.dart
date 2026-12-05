import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import '../../core/db/app_database.dart';
import '../../core/log.dart';
import '../../core/widgets/error_copy.dart';
import '../recording/recording_controller.dart';
import '../settings/data/settings_repository.dart';
import '../settings/settings_providers.dart';
import '../summarization/summarizer.dart';
import '../transcription/model_downloader.dart';

/// Size of the speech model in bytes. UNVERIFIED: recalled from the whisper.cpp
/// model list, not measured from the server. It is only used for the size
/// label and the total on the choice screen; the progress screen shows the
/// real Content-Length, and the file itself is checked against that.
const int kSpeechModelApproxBytes = 77691713;

/// "469 MB". One format everywhere, matching the summary download dialog and
/// the settings screen (binary megabytes of the declared file size).
String formatModelSize(int bytes) => '${(bytes / (1024 * 1024)).round()} MB';

/// "34 MB of 74 MB", or just "34 MB" while the total is unknown.
String formatProgress(int received, int total) => total > 0
    ? '${formatModelSize(received)} of ${formatModelSize(total)}'
    : formatModelSize(received);

/// Whole percent, clamped; 0 when the total is unknown.
int progressPercent(int received, int total) =>
    total > 0 ? (received * 100 ~/ total).clamp(0, 100) : 0;

/// True when the first-run flow should be shown: the flag is absent and the
/// database holds no notes. A returning user (notes already exist, for
/// example after an update from a version without first run) never sees it;
/// the flag is set for them so the check is not repeated.
Future<bool> firstRunPending(AppDatabase db) async {
  final repo = SettingsRepository(db);
  try {
    if (await repo.firstRunDone()) return false;
    final anyNote = await (db.select(db.notes)..limit(1)).get();
    if (anyNote.isNotEmpty) {
      await repo.setFirstRunDone();
      return false;
    }
    return true;
  } catch (e, st) {
    // Never block the app on a settings read problem.
    loge('first-run', 'could not decide; skipping first run', e, st);
    return false;
  }
}

/// Where model files live. Behind an interface so tests use a temp folder.
abstract class ModelStore {
  Future<String> summaryPath(SummaryModel model);
  Future<String> speechPath(WhisperModel model);
}

/// The same locations the transcriber and summarizer read from, so a model
/// downloaded here is found afterwards (`isReady` checks the exact size).
class DeviceModelStore implements ModelStore {
  @override
  Future<String> summaryPath(SummaryModel model) async =>
      LlamaSummarizer.modelPath(
        await LlamaSummarizer.defaultModelsDir(),
        model,
      );

  @override
  Future<String> speechPath(WhisperModel model) =>
      WhisperController().getPath(model);
}

/// App start: remove `.part` files a killed download left behind (QA-006).
/// Nothing is downloading yet, so every `.part` in the model folders is stale.
/// Finished model files are never touched.
Future<void> cleanStaleModelParts() async {
  try {
    final summaryDir = await LlamaSummarizer.defaultModelsDir();
    final speechFile = await WhisperController().getPath(WhisperModel.tiny);
    await ModelDownloader.removeStaleParts([
      summaryDir,
      File(speechFile).parent.path,
    ]);
  } catch (e, st) {
    loge('model', 'stale .part cleanup failed', e, st);
  }
}

/// Free space where the models go. `null` when it cannot be read; the
/// download then simply starts and a full disk is reported when it happens.
abstract class StorageProbe {
  Future<int?> freeBytes(String path);
}

/// "Available" column of `df -k` output for one path, in bytes; null when the
/// text is not recognised.
int? parseDfFreeBytes(String output) {
  final lines = output.trim().split('\n');
  if (lines.length < 2) return null;
  final cols = lines.last.trim().split(RegExp(r'\s+'));
  if (cols.length < 4) return null;
  final kb = int.tryParse(cols[3]);
  return kb == null ? null : kb * 1024;
}

/// Reads free space with the system `df`: no plugin, no permission. Any
/// problem (no `df`, a platform that forbids processes) gives null.
class DfStorageProbe implements StorageProbe {
  @override
  Future<int?> freeBytes(String path) async {
    try {
      // The folder may not exist yet: ask about the nearest existing parent.
      var dir = Directory(path);
      while (!await dir.exists() && dir.parent.path != dir.path) {
        dir = dir.parent;
      }
      final r = await Process.run('df', [
        '-k',
        dir.path,
      ]).timeout(const Duration(seconds: 5));
      return r.exitCode == 0 ? parseDfFreeBytes('${r.stdout}') : null;
    } catch (_) {
      return null;
    }
  }
}

final storageProbeProvider = Provider<StorageProbe>((ref) => DfStorageProbe());

final modelStoreProvider = Provider<ModelStore>((ref) => DeviceModelStore());

final modelDownloaderProvider = Provider<ModelDownloader>(
  (ref) => ModelDownloader(),
);

enum FirstRunStep { welcome, choice, download, microphone }

enum DownloadStatus { pending, running, done, failed }

@immutable
class DownloadItem {
  const DownloadItem({
    required this.id,
    required this.label,
    this.received = 0,
    this.total = -1,
    this.status = DownloadStatus.pending,
    this.failure,
  });

  /// Stable key part for widget tests: `speech` or `summary`.
  final String id;
  final String label;
  final int received;
  final int total;
  final DownloadStatus status;
  final ModelDownloadFailure? failure;

  DownloadItem copyWith({
    int? received,
    int? total,
    DownloadStatus? status,
    ModelDownloadFailure? failure,
    bool clearFailure = false,
  }) => DownloadItem(
    id: id,
    label: label,
    received: received ?? this.received,
    total: total ?? this.total,
    status: status ?? this.status,
    failure: clearFailure ? null : (failure ?? this.failure),
  );
}

@immutable
class FirstRunState {
  const FirstRunState({
    this.step = FirstRunStep.welcome,
    this.summaryModel = SummaryModel.qwen15,
    this.items = const [],
    this.cancelled = false,
    this.micDenied = false,
    this.finished = false,
    this.spaceNeeded,
  });

  final FirstRunStep step;

  /// Better (1.5B) is preselected (D-011).
  final SummaryModel summaryModel;
  final List<DownloadItem> items;

  /// The last download was cancelled by the user (shown once as a snackbar on
  /// the choice screen).
  final bool cancelled;
  final bool micDenied;

  /// The flag is saved and the flow can hand over to the notes list.
  final bool finished;

  /// Bytes the failed download still needs, set when the failure is lack of
  /// space (the card names it).
  final int? spaceNeeded;

  bool get downloading => items.any((i) => i.status == DownloadStatus.running);
  bool get failed => items.any((i) => i.status == DownloadStatus.failed);
  bool get allDone =>
      items.isNotEmpty && items.every((i) => i.status == DownloadStatus.done);

  /// Speech model plus the chosen summary model, in bytes (for the button).
  /// The faster, smaller summary model can still be picked.
  bool get canChooseSmaller => summaryModel != SummaryModel.qwen05;

  /// Bytes one download item needs.
  int bytesFor(DownloadItem item) =>
      item.id == 'speech' ? kSpeechModelApproxBytes : summaryModel.bytes;

  int get totalBytes => kSpeechModelApproxBytes + summaryModel.bytes;

  FirstRunState copyWith({
    FirstRunStep? step,
    SummaryModel? summaryModel,
    List<DownloadItem>? items,
    bool? cancelled,
    bool? micDenied,
    bool? finished,
    int? spaceNeeded,
    bool clearSpaceNeeded = false,
  }) => FirstRunState(
    step: step ?? this.step,
    summaryModel: summaryModel ?? this.summaryModel,
    items: items ?? this.items,
    cancelled: cancelled ?? this.cancelled,
    micDenied: micDenied ?? this.micDenied,
    finished: finished ?? this.finished,
    spaceNeeded: clearSpaceNeeded ? null : (spaceNeeded ?? this.spaceNeeded),
  );
}

/// The first-run state machine: welcome, model choice, downloads, microphone.
/// Nothing is downloaded until [startDownload] is called from a tap.
class FirstRunController extends Notifier<FirstRunState> {
  DownloadCancelToken? _token;
  var _run = 0;

  @override
  FirstRunState build() {
    ref.onDispose(() => _token?.cancel());
    return const FirstRunState();
  }

  void next() {
    if (state.step == FirstRunStep.welcome) {
      state = state.copyWith(step: FirstRunStep.choice);
    }
  }

  void choose(SummaryModel model) {
    if (state.step == FirstRunStep.choice) {
      state = state.copyWith(summaryModel: model, cancelled: false);
    }
  }

  /// Clears the one-time "cancelled" notice after it was shown.
  void acknowledgeCancelled() => state = state.copyWith(cancelled: false);

  /// "Skip, set up later": no download, straight to the notes list. Models
  /// are fetched on demand later with the existing confirm dialog (D-004).
  Future<void> skip() => _finish();

  /// "Download and continue": saves the choice, then fetches the speech model
  /// and the chosen summary model, one after the other.
  Future<void> startDownload() async {
    if (state.step != FirstRunStep.choice || state.downloading) return;
    final model = state.summaryModel;
    // Change the step before the first await so a second tap is ignored.
    state = state.copyWith(
      step: FirstRunStep.download,
      cancelled: false,
      items: const [
        DownloadItem(id: 'speech', label: 'Speech model'),
        DownloadItem(id: 'summary', label: 'Summary model'),
      ],
    );
    await ref.read(settingsProvider.notifier).setSummaryModel(model);
    await _runPending();
  }

  /// Restarts only the file(s) that failed.
  Future<void> retry() async {
    if (state.step != FirstRunStep.download || state.downloading) return;
    await _runPending();
  }

  /// Stops the running download; the `.part` file is removed by the
  /// downloader. Returns to the choice screen.
  void cancel() {
    if (state.step != FirstRunStep.download) return;
    _run++; // invalidates the running loop
    _token?.cancel();
    _token = null;
    state = state.copyWith(
      step: FirstRunStep.choice,
      items: const [],
      cancelled: true,
    );
  }

  /// After "not enough space": back to the choice screen with the smaller
  /// summary model selected, nothing downloaded yet.
  void chooseSmallerModel() {
    if (state.step != FirstRunStep.download || state.downloading) return;
    _run++;
    state = state.copyWith(
      step: FirstRunStep.choice,
      summaryModel: SummaryModel.qwen05,
      items: const [],
      clearSpaceNeeded: true,
    );
  }

  /// After a failure: carry on without the missing file(s).
  void continueWithout() {
    if (state.step != FirstRunStep.download || state.downloading) return;
    state = state.copyWith(step: FirstRunStep.microphone);
  }

  /// Called by the screen when every file is complete.
  void downloadsAcknowledged() {
    if (state.step == FirstRunStep.download && state.allDone) {
      state = state.copyWith(step: FirstRunStep.microphone);
    }
  }

  /// "Allow microphone": the rationale has been on screen, so the system
  /// prompt (inside `hasPermission`) may now be requested.
  Future<void> allowMicrophone() async {
    var granted = false;
    try {
      granted = await ref.read(recorderServiceProvider).hasPermission();
    } catch (e, st) {
      loge('first-run', 'permission request failed', e, st);
    }
    if (granted) {
      await _finish();
    } else if (ref.mounted) {
      state = state.copyWith(micDenied: true);
    }
  }

  /// "Not now" (or "Continue" after a denial).
  Future<void> skipMicrophone() => _finish();

  Future<void> _finish() async {
    try {
      await ref.read(settingsRepositoryProvider).setFirstRunDone();
    } catch (e, st) {
      loge('first-run', 'could not save the first-run flag', e, st);
    }
    if (ref.mounted) state = state.copyWith(finished: true);
  }

  Future<void> _runPending() async {
    final run = ++_run;
    final token = _token = DownloadCancelToken();
    final model = state.summaryModel;
    final store = ref.read(modelStoreProvider);
    final downloader = ref.read(modelDownloaderProvider);

    // Not enough room: say so before a single byte is requested.
    final needed = [
      for (final i in state.items)
        if (i.status != DownloadStatus.done) state.bytesFor(i),
    ].fold(0, (a, b) => a + b);
    final probeDir = File(await store.summaryPath(model)).parent.path;
    final free = await ref.read(storageProbeProvider).freeBytes(probeDir);
    if (!ref.mounted || run != _run) return;
    if (free != null && needed > 0 && free < needed) {
      final first = state.items.firstWhere(
        (i) => i.status != DownloadStatus.done,
      );
      state = state.copyWith(
        spaceNeeded: needed,
        items: [
          for (final i in state.items)
            i.id == first.id
                ? i.copyWith(
                    status: DownloadStatus.failed,
                    failure: ModelDownloadFailure.storage,
                  )
                : i,
        ],
      );
      return;
    }
    state = state.copyWith(clearSpaceNeeded: true);

    bool current() => ref.mounted && run == _run && !token.isCancelled;

    void update(String id, DownloadItem Function(DownloadItem) f) {
      if (!current()) return;
      state = state.copyWith(
        items: [for (final i in state.items) i.id == id ? f(i) : i],
      );
    }

    for (final item in List.of(state.items)) {
      if (item.status == DownloadStatus.done) continue;
      if (!current()) return;
      update(
        item.id,
        (i) => i.copyWith(status: DownloadStatus.running, clearFailure: true),
      );
      try {
        final whisper = ref.read(settingsProvider).whisperModel;
        final isSpeech = item.id == 'speech';
        final uri = isSpeech ? whisper.modelUri : Uri.parse(model.url);
        final path = isSpeech
            ? await store.speechPath(whisper)
            : await store.summaryPath(model);
        var lastPercent = -1;
        await downloader.ensure(
          uri,
          path,
          expectedBytes: isSpeech ? null : model.bytes,
          cancel: token,
          onProgress: (received, total) {
            // One state change per whole percent: the bar stays smooth
            // without rebuilding the page for every network chunk.
            // Unknown total: one change per whole megabyte instead.
            final bucket = total > 0
                ? progressPercent(received, total)
                : received >> 20;
            if (bucket == lastPercent) return;
            lastPercent = bucket;
            update(
              item.id,
              (i) => i.copyWith(received: received, total: total),
            );
          },
        );
        update(
          item.id,
          (i) => i.copyWith(
            status: DownloadStatus.done,
            received: i.total > 0 ? i.total : i.received,
          ),
        );
      } on ModelDownloadCancelled {
        return; // cancel() already reset the state
      } catch (e, st) {
        loge('first-run', 'download failed: ${item.id}', e, st);
        final kind = e is ModelDownloadException
            ? e.kind
            : ModelDownloadFailure.other;
        if (kind == ModelDownloadFailure.storage && current()) {
          state = state.copyWith(spaceNeeded: state.bytesFor(item));
        }
        update(
          item.id,
          (i) => i.copyWith(status: DownloadStatus.failed, failure: kind),
        );
        return;
      }
    }
  }
}

final firstRunControllerProvider =
    NotifierProvider.autoDispose<FirstRunController, FirstRunState>(
      FirstRunController.new,
    );

/// The card for a failed download. Fixed text only, never the exception. A
/// network failure is shown as offline; running out of space names the size.
ErrorCopy downloadErrorCopy(FirstRunState state) {
  final kind = state.items
      .where((i) => i.status == DownloadStatus.failed)
      .firstOrNull
      ?.failure;
  final needed = state.spaceNeeded;
  return switch (kind) {
    ModelDownloadFailure.network => ErrorCopies.offline,
    ModelDownloadFailure.storage when needed != null =>
      ErrorCopies.notEnoughSpace(
        needed,
        canChooseQuick: state.canChooseSmaller,
      ),
    _ => ErrorCopies.downloadFailed,
  };
}
