import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/first_run/first_run_controller.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/recording/recording_controller.dart';
import 'package:voice_notes_local/features/settings/data/settings_repository.dart';
import 'package:voice_notes_local/features/settings/settings_providers.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';
import 'package:voice_notes_local/features/transcription/model_downloader.dart';

import 'first_run_fakes.dart';

class _BrokenDb extends Mock implements AppDatabase {}

void main() {
  _dfTests();
  late AppDatabase db;
  late Directory tmp;
  late FakeDownloader downloader;
  late FakeRecorder recorder;
  late ProviderContainer container;

  setUp(() async {
    db = AppDatabase.inMemory();
    tmp = await Directory.systemTemp.createTemp('fr');
    downloader = FakeDownloader();
    recorder = FakeRecorder();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        modelDownloaderProvider.overrideWithValue(downloader),
        modelStoreProvider.overrideWithValue(FakeStore(tmp.path)),
        recorderServiceProvider.overrideWithValue(recorder),
        storageProbeProvider.overrideWithValue(FakeStorage()),
      ],
    );
    // A live listener, as the page has.
    container.listen(firstRunControllerProvider, (_, _) {});
  });

  tearDown(() async {
    container.dispose();
    await db.close();
    await tmp.delete(recursive: true);
  });

  FirstRunController ctl() =>
      container.read(firstRunControllerProvider.notifier);
  FirstRunState state() => container.read(firstRunControllerProvider);

  test('starts on the welcome step with Better preselected and no request', () {
    expect(state().step, FirstRunStep.welcome);
    expect(state().summaryModel, SummaryModel.qwen15);
    expect(downloader.requests, isEmpty);
  });

  test('moving through welcome and choice makes no request', () {
    ctl().next();
    expect(state().step, FirstRunStep.choice);
    ctl().choose(SummaryModel.qwen05);
    expect(state().summaryModel, SummaryModel.qwen05);
    expect(downloader.requests, isEmpty);
  });

  test('total is the speech model plus the chosen summary model', () {
    ctl().next();
    final better = state().totalBytes;
    ctl().choose(SummaryModel.qwen05);
    expect(
      better - state().totalBytes,
      SummaryModel.qwen15.bytes - SummaryModel.qwen05.bytes,
    );
  });

  test('Quick is saved to settings and only its files are requested', () async {
    ctl().next();
    ctl().choose(SummaryModel.qwen05);
    await ctl().startDownload();

    expect(container.read(settingsProvider).summaryModel, SummaryModel.qwen05);
    expect(
      (await SettingsRepository(db).load()).summaryModel,
      SummaryModel.qwen05,
    );
    expect(
      downloader.requests.map((u) => u.host),
      everyElement('huggingface.co'),
    );
    expect(downloader.requests.length, 2);
    expect(downloader.requests.map((u) => u.path), [
      contains('ggml-tiny.bin'),
      contains('qwen2.5-0.5b'),
    ]);
    // The summary file is verified against the declared byte size.
    expect(downloader.expectedBytes, [null, SummaryModel.qwen05.bytes]);
    expect(state().allDone, isTrue);
  });

  test('Better requests the 1.5B file', () async {
    ctl().next();
    await ctl().startDownload();
    expect(downloader.requests.last.path, contains('qwen2.5-1.5b'));
    expect(downloader.expectedBytes.last, SummaryModel.qwen15.bytes);
  });

  test('progress is reported per file (0, half, full)', () async {
    final seen = <double>[];
    downloader.script = (uri, onProgress) async {
      onProgress?.call(500, 1000);
    };
    ctl().next();
    container.listen(firstRunControllerProvider, (_, s) {
      for (final i in s.items) {
        if (i.id == 'speech' && i.total > 0) seen.add(i.received / i.total);
      }
    });
    await ctl().startDownload();
    expect(seen, containsAllInOrder([0.0, 0.5, 1.0]));
  });

  test('a download started on Continue is found by the summarizer', () async {
    downloader.writeFiles = true;
    ctl().next();
    ctl().choose(SummaryModel.qwen05);
    await ctl().startDownload();

    final summarizer = LlamaSummarizer(
      model: SummaryModel.qwen05,
      modelsDir: () async => tmp.path,
    );
    expect(await summarizer.isReady(), isTrue);
    final other = LlamaSummarizer(
      model: SummaryModel.qwen15,
      modelsDir: () async => tmp.path,
    );
    expect(await other.isReady(), isFalse);
  });

  test('a double tap on Download starts one run only', () async {
    ctl().next();
    final a = ctl().startDownload();
    final b = ctl().startDownload();
    await Future.wait([a, b]);
    expect(downloader.requests.length, 2); // speech + summary, once
  });

  group('failures', () {
    Future<void> failOnSummary(ModelDownloadFailure kind) async {
      downloader.script = (uri, _) async {
        if (uri.path.contains('qwen')) {
          throw ModelDownloadException('x', kind: kind);
        }
      };
      ctl().next();
      await ctl().startDownload();
    }

    test('the failing file is marked failed with its reason', () async {
      await failOnSummary(ModelDownloadFailure.network);
      final items = state().items;
      expect(items[0].status, DownloadStatus.done);
      expect(items[1].status, DownloadStatus.failed);
      expect(items[1].failure, ModelDownloadFailure.network);
      expect(state().failed, isTrue);
      expect(state().step, FirstRunStep.download);
    });

    test('an unexpected error is a generic failure, not a crash', () async {
      downloader.script = (_, _) async => throw StateError('boom');
      ctl().next();
      await ctl().startDownload();
      expect(state().items.first.status, DownloadStatus.failed);
      expect(state().items.first.failure, ModelDownloadFailure.other);
    });

    test('retry restarts only the failed file', () async {
      await failOnSummary(ModelDownloadFailure.storage);
      expect(downloader.requests.length, 2);
      downloader.script = null; // the problem is fixed
      await ctl().retry();

      expect(downloader.requests.length, 3);
      expect(downloader.requests.last.path, contains('qwen'));
      expect(state().allDone, isTrue);
    });

    test('continue without it moves to the microphone step', () async {
      await failOnSummary(ModelDownloadFailure.network);
      ctl().continueWithout();
      expect(state().step, FirstRunStep.microphone);
    });

    test('cards never contain raw error text', () {
      for (final k in [...ModelDownloadFailure.values, null]) {
        final s = FirstRunState(
          spaceNeeded: 1 << 30,
          items: [
            DownloadItem(
              id: 'summary',
              label: 'x',
              status: DownloadStatus.failed,
              failure: k,
            ),
          ],
        );
        final c = downloadErrorCopy(s);
        for (final t in [c.title, c.message]) {
          expect(t, isNot(contains('Exception')));
          expect(t, isNot(contains('/')));
        }
        expect(c.message, endsWith('.'));
      }
    });
  });

  group('cancel', () {
    test('cancel stops the run and returns to the choice screen', () async {
      final gate = Completer<void>();
      downloader.script = (_, _) => gate.future;
      ctl().next();
      final run = ctl().startDownload();
      await Future<void>.delayed(Duration.zero);
      expect(state().downloading, isTrue);

      ctl().cancel();
      gate.complete();
      await run;

      expect(state().step, FirstRunStep.choice);
      expect(state().items, isEmpty);
      expect(state().cancelled, isTrue);
      // The second file was never requested.
      expect(downloader.requests.length, 1);
    });

    test('leaving the screen (dispose) cancels the running download', () async {
      final gate = Completer<void>();
      downloader.script = (_, _) => gate.future;
      ctl().next();
      final run = ctl().startDownload();
      await Future<void>.delayed(Duration.zero);

      container.dispose();
      gate.complete();
      await run;

      // The second file was never started.
      expect(downloader.requests.length, 1);
      // tearDown disposes the container again; give it a fresh one.
      container = ProviderContainer();
    });

    test('choosing again after a cancel starts fresh', () async {
      ctl().next();
      final gate = Completer<void>();
      downloader.script = (_, _) => gate.future;
      final run = ctl().startDownload();
      await Future<void>.delayed(Duration.zero);
      ctl().cancel();
      gate.complete();
      await run;

      downloader.script = null;
      await ctl().startDownload();
      expect(state().allDone, isTrue);
    });
  });

  group('skip', () {
    test('Skip sets the flag, starts nothing and finishes', () async {
      ctl().next();
      await ctl().skip();
      expect(downloader.requests, isEmpty);
      expect(state().finished, isTrue);
      expect(await SettingsRepository(db).firstRunDone(), isTrue);
      // The default choice is untouched.
      expect(
        container.read(settingsProvider).summaryModel,
        SummaryModel.qwen15,
      );
    });
  });

  group('microphone', () {
    Future<void> toMic() async {
      ctl().next();
      await ctl().startDownload();
      ctl().downloadsAcknowledged();
      expect(state().step, FirstRunStep.microphone);
    }

    test('nothing asks for the permission before the user taps', () async {
      await toMic();
      expect(recorder.log, isEmpty);
    });

    test('Allow requests the permission, then finishes when granted', () async {
      await toMic();
      await ctl().allowMicrophone();
      expect(recorder.log, ['permission requested']);
      expect(state().finished, isTrue);
      expect(await SettingsRepository(db).firstRunDone(), isTrue);
    });

    test(
      'a denial stays on the step with a hint, then Continue finishes',
      () async {
        container.dispose();
        recorder = FakeRecorder(permitted: false);
        container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            modelDownloaderProvider.overrideWithValue(downloader),
            modelStoreProvider.overrideWithValue(FakeStore(tmp.path)),
            recorderServiceProvider.overrideWithValue(recorder),
          ],
        );
        container.listen(firstRunControllerProvider, (_, _) {});
        await toMic();
        await ctl().allowMicrophone();
        expect(state().micDenied, isTrue);
        expect(state().finished, isFalse);
        await ctl().skipMicrophone();
        expect(state().finished, isTrue);
      },
    );

    test('Not now never asks for the permission', () async {
      await toMic();
      await ctl().skipMicrophone();
      expect(recorder.log, isEmpty);
      expect(state().finished, isTrue);
    });
  });

  group('firstRunPending', () {
    test('true for an empty database', () async {
      expect(await firstRunPending(db), isTrue);
    });

    test('false once the flag is saved', () async {
      await SettingsRepository(db).setFirstRunDone();
      expect(await firstRunPending(db), isFalse);
    });

    test('false for a returning user with notes, and sets the flag', () async {
      await container.read(notesRepositoryProvider).create(title: 'old');
      expect(await firstRunPending(db), isFalse);
      expect(await SettingsRepository(db).firstRunDone(), isTrue);
    });

    test('a deleted note still counts as a returning user', () async {
      final repo = container.read(notesRepositoryProvider);
      final id = await repo.create(title: 'old');
      await repo.deleteNote(id);
      expect(await firstRunPending(db), isFalse);
    });

    test('an unreadable database never blocks the app', () async {
      expect(await firstRunPending(_BrokenDb()), isFalse);
    });
  });

  test('size formats match the downloader constants', () {
    expect(formatModelSize(SummaryModel.qwen05.bytes), '469 MB');
    expect(formatModelSize(SummaryModel.qwen15.bytes), '1066 MB');
    expect(
      formatProgress(36 * 1024 * 1024, 74 * 1024 * 1024),
      '36 MB of 74 MB',
    );
    expect(formatProgress(1024 * 1024, -1), '1 MB');
    expect(progressPercent(50, 100), 50);
    expect(progressPercent(500, 100), 100);
    expect(progressPercent(5, -1), 0);
  });
}

void _dfTests() {
  group('parseDfFreeBytes', () {
    test('reads the Available column of df -k', () {
      const out =
          'Filesystem 1K-blocks Used Available Use% Mounted on\n'
          '/dev/block/dm-9 113000000 60000000 52000000 54% /data\n';
      expect(parseDfFreeBytes(out), 52000000 * 1024);
    });

    test('unrecognised output gives null', () {
      expect(parseDfFreeBytes(''), isNull);
      expect(parseDfFreeBytes('only one line'), isNull);
      expect(parseDfFreeBytes('h\nfs a b c'), isNull);
    });
  });
}
