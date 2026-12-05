import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/app.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/core/theme/app_theme.dart';
import 'package:voice_notes_local/features/first_run/first_run_controller.dart';
import 'package:voice_notes_local/features/first_run/first_run_page.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/notes/ui/notes_page.dart';
import 'package:voice_notes_local/features/recording/recording_controller.dart';
import 'package:voice_notes_local/features/settings/data/settings_repository.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';
import 'package:voice_notes_local/features/transcription/model_downloader.dart';

import 'first_run_fakes.dart';

void main() {
  late AppDatabase db;
  late Directory tmp;
  late FakeDownloader downloader;
  late FakeRecorder recorder;
  late FakeStorage storage;
  late List<String> events;
  var doneCalls = 0;

  setUp(() async {
    db = AppDatabase.inMemory();
    tmp = await Directory.systemTemp.createTemp('frw');
    downloader = FakeDownloader();
    events = [];
    recorder = FakeRecorder(log: events);
    storage = FakeStorage();
    doneCalls = 0;
  });
  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }

  List<Object> overrides() => [
    databaseProvider.overrideWithValue(db),
    modelDownloaderProvider.overrideWithValue(downloader),
    modelStoreProvider.overrideWithValue(FakeStore(tmp.path)),
    recorderServiceProvider.overrideWithValue(recorder),
    storageProbeProvider.overrideWithValue(storage),
  ];

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    Brightness brightness = Brightness.light,
    bool reduceMotion = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        // ignore: argument_type_not_assignable
        overrides: overrides().cast(),
        child: MaterialApp(
          theme: brightness == Brightness.light
              ? AppTheme.light
              : AppTheme.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: reduceMotion,
            ),
            child: child!,
          ),
          home: FirstRunPage(onDone: () => doneCalls++),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(Key(key));
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }

  /// Taps "Download": the choice is written to the database first, which
  /// needs real async time outside the fake-async test clock.
  Future<void> download(WidgetTester tester) async {
    await tapKey(tester, 'first-run-download');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }

  Future<void> toChoice(WidgetTester tester) async {
    await tapKey(tester, 'first-run-continue');
  }

  group('welcome', () {
    testWidgets('states the privacy promise and the download source', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('Notes you speak, kept on your phone'), findsOneWidget);
      expect(
        find.textContaining('No note content leaves your phone'),
        findsOneWidget,
      );
      expect(find.textContaining('huggingface.co'), findsOneWidget);
      expect(find.text('Step 1 of 4'), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      expect(find.byType(AppBar), findsNothing);
      expect(downloader.requests, isEmpty);
      await unmount(tester);
    });

    testWidgets('has no account, analytics or cloud wording', (tester) async {
      await pump(tester);
      final text = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .join(' ')
          .toLowerCase();
      for (final word in ['sign in', 'analytics', 'cloud ', 'sync']) {
        expect(text, isNot(contains(word)));
      }
      await unmount(tester);
    });
  });

  group('model choice', () {
    testWidgets('shows both sizes from the downloader constants, Better '
        'preselected', (tester) async {
      await pump(tester);
      await toChoice(tester);

      expect(find.text('Choose summary quality'), findsOneWidget);
      expect(find.text('Step 2 of 4'), findsOneWidget);
      expect(
        find.textContaining(formatModelSize(SummaryModel.qwen15.bytes)),
        findsWidgets,
      );
      expect(
        find.textContaining(formatModelSize(SummaryModel.qwen05.bytes)),
        findsOneWidget,
      );
      expect(find.text('Recommended'), findsOneWidget);
      final better = tester.widget<RadioListTile<SummaryModel>>(
        find.descendant(
          of: find.byKey(const Key('first-run-model-better')),
          matching: find.byType(RadioListTile<SummaryModel>),
        ),
      );
      expect(better.value, SummaryModel.qwen15);
      expect(
        tester
            .widgetList<RadioListTile<SummaryModel>>(
              find.byType(RadioListTile<SummaryModel>),
            )
            .length,
        2,
      );
      expect(
        find.textContaining('Downloads come from huggingface.co'),
        findsOneWidget,
      );
      expect(
        find.textContaining('No note content is ever sent'),
        findsOneWidget,
      );
      expect(find.textContaining('Use Wi-Fi'), findsOneWidget);
      expect(downloader.requests, isEmpty, reason: 'no request before a tap');
      await unmount(tester);
    });

    testWidgets('the download button shows the total and follows the choice', (
      tester,
    ) async {
      await pump(tester);
      await toChoice(tester);
      String label() => tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('first-run-download')),
              matching: find.byType(Text),
            ),
          )
          .data!;
      final better =
          'Download ${formatModelSize(kSpeechModelApproxBytes + SummaryModel.qwen15.bytes)}';
      final quick =
          'Download ${formatModelSize(kSpeechModelApproxBytes + SummaryModel.qwen05.bytes)}';
      expect(label(), better);

      await tester.tap(find.byKey(const Key('first-run-model-quick')));
      await tester.pump();
      expect(label(), quick);
      expect(downloader.requests, isEmpty);
      await unmount(tester);
    });

    testWidgets('Skip finishes without any download and saves the flag', (
      tester,
    ) async {
      await pump(tester);
      await toChoice(tester);
      await tapKey(tester, 'first-run-skip');
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();

      expect(doneCalls, 1);
      expect(downloader.requests, isEmpty);
      expect(
        await tester.runAsync(() => SettingsRepository(db).firstRunDone()),
        isTrue,
      );
      await unmount(tester);
    });
  });

  group('download', () {
    testWidgets('renders 0, 50 and 100 percent from the download stream', (
      tester,
    ) async {
      final half = Completer<void>();
      final full = Completer<void>();
      downloader.script = (uri, onProgress) async {
        if (uri.path.contains('qwen')) {
          onProgress?.call(
            SummaryModel.qwen15.bytes ~/ 2,
            SummaryModel.qwen15.bytes,
          );
          await half.future;
          onProgress?.call(
            SummaryModel.qwen15.bytes,
            SummaryModel.qwen15.bytes,
          );
          await full.future;
        }
      };
      await pump(tester);
      await toChoice(tester);
      await download(tester);

      double? value(String id) => tester
          .widget<LinearProgressIndicator>(
            find.byKey(Key('first-run-progress-$id')),
          )
          .value;

      expect(find.text('Downloading models'), findsOneWidget);
      expect(find.text('Step 3 of 4'), findsOneWidget);
      expect(find.text('Speech model'), findsOneWidget);
      expect(value('speech'), 1);
      expect(value('summary'), closeTo(0.5, 0.01));
      expect(find.textContaining('533 MB of 1066 MB'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Summary model')), findsWidgets);

      half.complete();
      await tester.pump();
      await tester.pump();
      expect(value('summary'), 1);
      expect(find.byKey(const Key('first-run-cancel')), findsOneWidget);
      full.complete();
      await tester.pump();
      await tester.pump();
      await unmount(tester);
    });

    testWidgets('exposes progress as a percentage to screen readers', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final gate = Completer<void>();
      downloader.script = (uri, onProgress) async {
        if (uri.path.contains('qwen')) {
          onProgress?.call(
            SummaryModel.qwen15.bytes ~/ 2,
            SummaryModel.qwen15.bytes,
          );
          await gate.future;
        }
      };
      await pump(tester);
      await toChoice(tester);
      await download(tester);

      final node = find.semantics.byValue('50 percent');
      expect(node, findsOneWidget);
      expect(node.evaluate().single.label, 'Summary model');
      gate.complete();
      await tester.pump();
      await tester.pump();
      handle.dispose();
      await unmount(tester);
    });

    testWidgets('a failure shows an error card with Retry; Retry resumes', (
      tester,
    ) async {
      downloader.script = (uri, _) async {
        if (uri.path.contains('qwen')) {
          throw ModelDownloadException(
            'HTTP 503 for $uri',
            kind: ModelDownloadFailure.network,
          );
        }
      };
      await pump(tester);
      await toChoice(tester);
      await download(tester);

      expect(find.byKey(const Key('first-run-error')), findsOneWidget);
      // A network failure is the offline card, with fixed text.
      expect(find.byKey(const Key('error-offline')), findsOneWidget);
      expect(find.text('You are offline'), findsOneWidget);
      expect(find.textContaining('huggingface.co'), findsOneWidget);
      expect(
        find.textContaining('503'),
        findsNothing,
        reason: 'raw error text is never shown',
      );
      expect(find.byKey(const Key('first-run-retry')), findsOneWidget);
      expect(
        find.byKey(const Key('first-run-continue-without')),
        findsOneWidget,
      );
      final bar = tester.widget<LinearProgressIndicator>(
        find.byKey(const Key('first-run-progress-summary')),
      );
      expect(bar.color, AppTheme.light.colorScheme.error);

      downloader.script = null;
      await tapKey(tester, 'first-run-retry');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Allow the microphone'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('low storage has its own message', (tester) async {
      downloader.script = (uri, _) async =>
          throw ModelDownloadException('x', kind: ModelDownloadFailure.storage);
      await pump(tester);
      await toChoice(tester);
      await download(tester);
      expect(find.byKey(const Key('error-not-enough-space')), findsOneWidget);
      expect(find.text('Not enough space'), findsOneWidget);
      // The speech model failed first: its size is named.
      expect(find.textContaining('about 74 MB free'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('too little free space blocks the download before any bytes', (
      tester,
    ) async {
      storage.free = 300 * 1024 * 1024;
      await pump(tester);
      await toChoice(tester);
      await download(tester);
      expect(downloader.requests, isEmpty);
      expect(find.byKey(const Key('error-not-enough-space')), findsOneWidget);
      // Names what is needed: speech model plus the 1.5B summary model.
      expect(find.textContaining('about 1.1 GB free'), findsOneWidget);
      expect(find.byKey(const Key('first-run-retry')), findsOneWidget);
      expect(
        find.byKey(const Key('first-run-continue-without')),
        findsOneWidget,
      );
      await unmount(tester);
    });

    testWidgets('Choose faster summaries returns to the choice screen', (
      tester,
    ) async {
      storage.free = 300 * 1024 * 1024;
      await pump(tester);
      await toChoice(tester);
      await download(tester);
      await tapKey(tester, 'first-run-choose-smaller');
      await tester.pump();
      expect(find.text('Choose summary quality'), findsOneWidget);
      expect(
        find.textContaining('Download 5'),
        findsOneWidget,
      ); // 0.5B + speech
      // Room again: the download now goes ahead.
      storage.free = 5 * 1024 * 1024 * 1024;
      await download(tester);
      expect(downloader.requests, isNotEmpty);
      await unmount(tester);
    });

    testWidgets('error card is a live region with a readable label', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      storage.free = 300 * 1024 * 1024;
      await pump(tester);
      await toChoice(tester);
      await download(tester);
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Not enough space[\s\S]*This needs about'),
        ),
        findsOneWidget,
      );
      final node = tester.getSemantics(
        find.bySemanticsLabel(RegExp('^Not enough space')),
      );
      expect(node.flagsCollection.isLiveRegion, isTrue);
      handle.dispose();
      await unmount(tester);
    });

    testWidgets('Continue without it goes to the microphone step', (
      tester,
    ) async {
      downloader.script = (uri, _) async => throw StateError('x');
      await pump(tester);
      await toChoice(tester);
      await download(tester);
      await tapKey(tester, 'first-run-continue-without');
      expect(find.text('Allow the microphone'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('Cancel returns to the choice screen with a notice', (
      tester,
    ) async {
      final gate = Completer<void>();
      downloader.script = (_, _) => gate.future;
      await pump(tester);
      await toChoice(tester);
      await download(tester);

      await tapKey(tester, 'first-run-cancel');
      gate.complete();
      await tester.pump();
      await tester.pump();

      expect(find.text('Choose summary quality'), findsOneWidget);
      expect(find.text('Cancelled. No partial file is kept.'), findsOneWidget);
      expect(downloader.requests.length, 1);
      await unmount(tester);
    });

    testWidgets('success advances to the microphone step after 600 ms', (
      tester,
    ) async {
      await pump(tester);
      await toChoice(tester);
      await download(tester);
      expect(find.text('Downloading models'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 599));
      expect(find.text('Downloading models'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2));
      expect(find.text('Allow the microphone'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('reduced motion advances at once', (tester) async {
      await pump(tester, reduceMotion: true);
      await toChoice(tester);
      await download(tester);
      expect(find.text('Allow the microphone'), findsOneWidget);
      await unmount(tester);
    });
  });

  group('microphone', () {
    Future<void> toMic(WidgetTester tester) async {
      await pump(tester, reduceMotion: true);
      await toChoice(tester);
      await download(tester);
    }

    testWidgets('the rationale is on screen before the permission is asked', (
      tester,
    ) async {
      await toMic(tester);
      expect(find.text('Allow the microphone'), findsOneWidget);
      expect(find.textContaining('Audio stays on this device'), findsOneWidget);
      expect(find.text('Step 4 of 4'), findsOneWidget);
      expect(events, isEmpty, reason: 'nothing asked yet');

      await tapKey(tester, 'first-run-mic-allow');
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      expect(events, ['permission requested']);
      expect(doneCalls, 1);
      await unmount(tester);
    });

    testWidgets('Not now never asks and still finishes', (tester) async {
      await toMic(tester);
      await tapKey(tester, 'first-run-mic-not-now');
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      expect(events, isEmpty);
      expect(doneCalls, 1);
      await unmount(tester);
    });

    testWidgets('a denial explains how to turn it on and lets the user '
        'continue', (tester) async {
      recorder = FakeRecorder(permitted: false, log: events);
      await toMic(tester);
      await tapKey(tester, 'first-run-mic-allow');
      await tester.pump();
      expect(find.byKey(const Key('first-run-mic-denied')), findsOneWidget);
      expect(doneCalls, 0);
      await tapKey(tester, 'first-run-mic-continue');
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      expect(doneCalls, 1);
      await unmount(tester);
    });
  });

  group('large text and dark', () {
    testWidgets('every step fits at 200% text', (tester) async {
      await pump(tester, textScale: 2, reduceMotion: true);
      // Welcome: the pinned button stays on screen.
      final cont = find.byKey(const Key('first-run-continue'));
      expect(
        tester.getBottomLeft(cont).dy,
        lessThanOrEqualTo(
          tester.view.physicalSize.height / tester.view.devicePixelRatio,
        ),
      );
      await tester.tap(cont);
      await tester.pump();
      expect(find.byKey(const Key('first-run-download')), findsOneWidget);
      expect(find.byKey(const Key('first-run-skip')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await download(tester);
      expect(find.byKey(const Key('first-run-mic-allow')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('the download and error layouts fit at 200% text', (
      tester,
    ) async {
      downloader.script = (uri, _) async => throw StateError('x');
      await pump(tester, textScale: 2);
      await tapKey(tester, 'first-run-continue');
      await download(tester);
      expect(find.byKey(const Key('first-run-retry')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('touch targets are at least 48 dp', (tester) async {
      await pump(tester);
      await tapKey(tester, 'first-run-continue');
      for (final key in [
        'first-run-download',
        'first-run-skip',
        'first-run-model-better',
        'first-run-model-quick',
      ]) {
        final size = tester.getSize(find.byKey(Key(key)));
        expect(size.height, greaterThanOrEqualTo(48), reason: key);
      }
      await unmount(tester);
    });

    testWidgets('dark theme renders every step without errors', (tester) async {
      await pump(tester, brightness: Brightness.dark, reduceMotion: true);
      await tapKey(tester, 'first-run-continue');
      expect(tester.takeException(), isNull);
      await download(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Allow the microphone'), findsOneWidget);
      await unmount(tester);
    });
  });

  group('in the app', () {
    testWidgets('showFirstRun false goes straight to the notes list', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          // ignore: argument_type_not_assignable
          overrides: overrides().cast(),
          child: const VoiceNotesApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NotesPage), findsOneWidget);
      expect(find.byType(FirstRunPage), findsNothing);
      await unmount(tester);
    });

    testWidgets('first run hands over to the notes list when finished', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          // ignore: argument_type_not_assignable
          overrides: overrides().cast(),
          child: const VoiceNotesApp(showFirstRun: true),
        ),
      );
      await tester.pump();
      expect(find.byType(FirstRunPage), findsOneWidget);
      await tapKey(tester, 'first-run-continue');
      await tapKey(tester, 'first-run-skip');
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.byType(NotesPage), findsOneWidget);
      expect(find.byType(FirstRunPage), findsNothing);
      await unmount(tester);
    });
  });
}
