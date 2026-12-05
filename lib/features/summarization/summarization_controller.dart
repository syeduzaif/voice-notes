import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/log.dart';
import '../notes/notes_providers.dart';
import '../settings/settings_providers.dart';
import 'summarizer.dart';

/// Transcripts shorter than this are not worth summarizing automatically.
const int kMinSummarizeChars = 40;

final selectedSummaryModelProvider =
    NotifierProvider<SelectedSummaryModel, SummaryModel>(
      SelectedSummaryModel.new,
    );

class SelectedSummaryModel extends Notifier<SummaryModel> {
  @override
  // Default is the 1.5B (D-011); the stored setting overrides it.
  SummaryModel build() =>
      ref.watch(settingsProvider.select((s) => s.summaryModel));

  void select(SummaryModel model) =>
      ref.read(settingsProvider.notifier).setSummaryModel(model);
}

final summarizerProvider = Provider<Summarizer>((ref) {
  final summarizer = LlamaSummarizer(
    model: ref.watch(selectedSummaryModelProvider),
  );
  ref.onDispose(summarizer.dispose);
  return summarizer;
});

enum SummaryStatus {
  running,
  failed,

  /// The last run finished but was not saved because the note changed (QA-002).
  /// The note screen shows a hint until the next run.
  dropped,
}

/// What became of a [SummarizationController.summarize] call.
enum SummaryOutcome {
  /// Summary and tasks were written to the note.
  saved,

  /// The model finished but the note had changed or was deleted meanwhile
  /// (D-006), so nothing was written.
  dropped,

  /// The model run failed; the note shows the failed state.
  failed,

  /// Another run for the note was already going, or the app was closing.
  skipped,
}

class SummarizationController extends Notifier<Map<int, SummaryStatus>> {
  @override
  Map<int, SummaryStatus> build() => const {};

  /// Called after a transcript is saved. Only runs when the model is already
  /// on the phone, so a multi-hundred-MB download never starts by surprise.
  Future<void> autoSummarize(int noteId, String transcript) async {
    if (transcript.length < kMinSummarizeChars) return;
    if (!await ref.read(summarizerProvider).isReady()) return;
    if (!ref.mounted) return;
    await summarize(noteId, transcript);
  }

  Future<SummaryOutcome> summarize(int noteId, String transcript) async {
    if (state[noteId] == SummaryStatus.running) return SummaryOutcome.skipped;
    state = {...state, noteId: SummaryStatus.running};
    try {
      final result = await ref.read(summarizerProvider).summarize(transcript);
      if (!ref.mounted) return SummaryOutcome.skipped;
      final repo = ref.read(notesRepositoryProvider);
      // Only store the summary if the transcript is still the text it was
      // made from; the user may have corrected it while the model ran.
      final saved = await repo.saveSummary(
        noteId,
        result.summary,
        result.tasks,
        ifTranscript: transcript,
      );
      // A dropped result logs no run (QA-001, QA-002).
      if (saved) {
        await repo.addSummaryRun(
          noteId: noteId,
          model: result.model,
          inputChars: transcript.length,
          outputChars: result.outputChars,
          elapsed: result.elapsed,
        );
      }
      if (!ref.mounted) return SummaryOutcome.skipped;
      if (saved) {
        state = {...state}..remove(noteId);
        return SummaryOutcome.saved;
      }
      state = {...state, noteId: SummaryStatus.dropped};
      return SummaryOutcome.dropped;
    } catch (e, st) {
      loge('sum', 'note $noteId failed', e, st);
      if (!ref.mounted) return SummaryOutcome.skipped;
      state = {...state, noteId: SummaryStatus.failed};
      return SummaryOutcome.failed;
    }
  }
}

final summarizationControllerProvider =
    NotifierProvider<SummarizationController, Map<int, SummaryStatus>>(
      SummarizationController.new,
    );
