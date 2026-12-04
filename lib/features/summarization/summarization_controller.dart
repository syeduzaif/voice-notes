import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/log.dart';
import '../notes/notes_providers.dart';
import 'summarizer.dart';

/// Transcripts shorter than this are not worth summarizing automatically.
const int kMinSummarizeChars = 40;

final selectedSummaryModelProvider =
    NotifierProvider<SelectedSummaryModel, SummaryModel>(
      SelectedSummaryModel.new,
    );

class SelectedSummaryModel extends Notifier<SummaryModel> {
  @override
  // 1.5B: far more faithful than 0.5B on-device (see README), ~2x slower.
  SummaryModel build() => SummaryModel.qwen15;

  void select(SummaryModel model) => state = model;
}

final summarizerProvider = Provider<Summarizer>((ref) {
  final summarizer = LlamaSummarizer(
    model: ref.watch(selectedSummaryModelProvider),
  );
  ref.onDispose(summarizer.dispose);
  return summarizer;
});

enum SummaryStatus { running, failed }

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

  Future<void> summarize(int noteId, String transcript) async {
    if (state[noteId] == SummaryStatus.running) return;
    state = {...state, noteId: SummaryStatus.running};
    try {
      final result = await ref.read(summarizerProvider).summarize(transcript);
      if (!ref.mounted) return;
      final repo = ref.read(notesRepositoryProvider);
      // Only store the summary if the transcript is still the text it was
      // made from; the user may have corrected it while the model ran.
      await repo.saveSummary(
        noteId,
        result.summary,
        result.tasks,
        ifTranscript: transcript,
      );
      await repo.addSummaryRun(
        noteId: noteId,
        model: result.model,
        inputChars: transcript.length,
        outputChars: result.outputChars,
        elapsed: result.elapsed,
      );
      if (!ref.mounted) return;
      state = {...state}..remove(noteId);
    } catch (e, st) {
      loge('sum', 'note $noteId failed', e, st);
      if (!ref.mounted) return;
      state = {...state, noteId: SummaryStatus.failed};
    }
  }
}

final summarizationControllerProvider =
    NotifierProvider<SummarizationController, Map<int, SummaryStatus>>(
      SummarizationController.new,
    );
