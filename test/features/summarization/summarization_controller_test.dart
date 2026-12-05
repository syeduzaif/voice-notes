import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/summarization/summarization_controller.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';

class FakeSummarizer implements Summarizer {
  FakeSummarizer({this.ready = true, this.fail = false});
  final bool ready;
  final bool fail;
  int calls = 0;

  @override
  Future<bool> isReady() async => ready;

  @override
  Future<SummaryResult> summarize(String transcript) async {
    calls++;
    if (fail) throw StateError('oom');
    return const SummaryResult(
      summary: 'Buy milk.',
      tasks: ['Buy milk', 'Call Sam'],
      elapsed: Duration(milliseconds: 1500),
      model: 'qwen2.5-0.5b',
      outputChars: 60,
    );
  }

  @override
  Future<void> dispose() async {}
}

const _long = 'I need to buy milk tomorrow morning and call Sam about lunch.';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.inMemory());
  tearDown(() => db.close());

  ProviderContainer containerWith(Summarizer s) {
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        summarizerProvider.overrideWithValue(s),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('summarize saves summary, tasks and a run', () async {
    final c = containerWith(FakeSummarizer());
    final repo = c.read(notesRepositoryProvider);
    final id = await repo.create();
    await repo.updateTranscript(id, _long);

    final outcome = await c
        .read(summarizationControllerProvider.notifier)
        .summarize(id, _long);

    expect(outcome, SummaryOutcome.saved);
    final note = (await db.select(db.notes).get()).single;
    expect(note.summary, 'Buy milk.');
    expect(note.tasks, 'Buy milk\nCall Sam');
    final run = (await db.select(db.summaryRuns).get()).single;
    expect(run.elapsedMs, 1500);
    expect(run.inputChars, _long.length);
    expect(c.read(summarizationControllerProvider), isEmpty);
  });

  test('failure marks the note failed and saves nothing', () async {
    final c = containerWith(FakeSummarizer(fail: true));
    final id = await c.read(notesRepositoryProvider).create();

    final outcome = await c
        .read(summarizationControllerProvider.notifier)
        .summarize(id, _long);

    expect(outcome, SummaryOutcome.failed);
    expect(c.read(summarizationControllerProvider)[id], SummaryStatus.failed);
    expect(await db.select(db.summaryRuns).get(), isEmpty);
  });

  test('auto-summarize skips when the model is not downloaded', () async {
    final fake = FakeSummarizer(ready: false);
    final c = containerWith(fake);
    final id = await c.read(notesRepositoryProvider).create();

    await c
        .read(summarizationControllerProvider.notifier)
        .autoSummarize(id, _long);

    expect(fake.calls, 0);
  });

  test('auto-summarize skips short transcripts', () async {
    final fake = FakeSummarizer();
    final c = containerWith(fake);
    final id = await c.read(notesRepositoryProvider).create();

    await c
        .read(summarizationControllerProvider.notifier)
        .autoSummarize(id, 'hi there');

    expect(fake.calls, 0);
  });

  test('auto-summarize runs when ready and long enough', () async {
    final fake = FakeSummarizer();
    final c = containerWith(fake);
    final id = await c.read(notesRepositoryProvider).create();

    await c
        .read(summarizationControllerProvider.notifier)
        .autoSummarize(id, _long);

    expect(fake.calls, 1);
  });

  test('default summary model is the 1.5B', () {
    final c = containerWith(FakeSummarizer());
    expect(c.read(selectedSummaryModelProvider), SummaryModel.qwen15);
  });

  test('model sizes are the verified file sizes', () {
    expect(SummaryModel.qwen05.bytes, 491400032);
    expect(SummaryModel.qwen05.megabytes, 469);
    expect(SummaryModel.qwen15.bytes, 1117320736);
  });

  test('a summary finishing after the user edited the transcript is dropped', () async {
    final c = containerWith(FakeSummarizer());
    final repo = c.read(notesRepositoryProvider);
    final id = await repo.create();
    await repo.updateTranscript(id, _long);

    // The user corrects the text; then a run that started on the old text ends.
    await repo.editTranscript(id, 'I need to buy bread tomorrow morning.');
    final outcome = await c
        .read(summarizationControllerProvider.notifier)
        .summarize(id, _long);

    expect(outcome, SummaryOutcome.dropped);
    final note = (await db.select(db.notes).get()).single;
    expect(note.summary, '');
    expect(note.tasks, '');
    expect(note.transcript, 'I need to buy bread tomorrow morning.');
    // QA-002: remembered as dropped (the note screen shows a hint), no run row.
    expect(c.read(summarizationControllerProvider)[id], SummaryStatus.dropped);
    expect(await db.select(db.summaryRuns).get(), isEmpty);
  });

  test('a summary for a deleted note is dropped', () async {
    final c = containerWith(FakeSummarizer());
    final repo = c.read(notesRepositoryProvider);
    final id = await repo.create();
    await repo.updateTranscript(id, _long);
    await repo.deleteNote(id);

    final outcome = await c
        .read(summarizationControllerProvider.notifier)
        .summarize(id, _long);

    expect(outcome, SummaryOutcome.dropped);
  });
}
