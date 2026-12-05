import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/core/theme/app_theme.dart';
import 'package:voice_notes_local/features/recording/audio_services.dart';
import 'package:voice_notes_local/features/recording/playback_controller.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';
import 'package:voice_notes_local/features/notes/note_sharing.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/notes/ui/note_detail_page.dart';
import 'package:voice_notes_local/features/summarization/summarization_controller.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';

class _FakeSummarizer implements Summarizer {
  _FakeSummarizer({this.ready = true});
  final bool ready;
  int calls = 0;
  Future<void> Function()? duringSummarize;

  @override
  Future<bool> isReady() async => ready;

  @override
  Future<SummaryResult> summarize(String transcript) async {
    calls++;
    await duringSummarize?.call();
    return const SummaryResult(
      summary: 'Fresh summary.',
      tasks: ['Fresh task'],
      elapsed: Duration(milliseconds: 10),
      model: 'fake',
      outputChars: 10,
    );
  }

  @override
  Future<void> dispose() async {}
}

class _FakePlayer implements PlayerService {
  @override
  Future<void> play(String path) async {}
  @override
  Future<void> stop() async {}
  @override
  Stream<void> get onComplete => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

void main() {
  late AppDatabase db;
  late NotesRepository repo;
  late _FakeSummarizer summarizer;
  late int noteId;
  final shared = <String>[];
  String? clipboard;

  setUp(() {
    db = AppDatabase.inMemory();
    repo = NotesRepository(db);
    summarizer = _FakeSummarizer();
    shared.clear();
    clipboard = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = (call.arguments as Map)['text'] as String;
          }
          return null;
        });
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    await db.close();
  });

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }

  Future<void> open(WidgetTester tester, {bool withSummary = true}) async {
    await tester.runAsync(() async {
      noteId = await repo.create();
      await repo.updateTranscript(noteId, 'buy mlik tomorrow morning please');
      if (withSummary) {
        await repo.saveSummary(noteId, 'Buy milk.', ['Buy milk']);
      }
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          summarizerProvider.overrideWithValue(summarizer),
          textSharerProvider.overrideWithValue(
            (text, {subject}) async => shared.add(text),
          ),
        ],
        child: MaterialApp(home: NoteDetailPage(noteId: noteId)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<String> storedTranscript(WidgetTester tester) async =>
      (await tester.runAsync(() => db.select(db.notes).get()))!
          .single
          .transcript;

  Future<void> startEditing(WidgetTester tester, String text) async {
    await tester.tap(find.byTooltip('Edit transcript'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('transcript-editor')), text);
    await tester.pump();
  }

  Future<void> tapSave(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
  }

  testWidgets('editing saves the text and offers to summarize again', (
    tester,
  ) async {
    await open(tester);
    await startEditing(tester, 'buy milk tomorrow morning please');
    await tapSave(tester);

    expect(await storedTranscript(tester), 'buy milk tomorrow morning please');
    expect(find.text('Transcript saved'), findsOneWidget);
    expect(find.textContaining('made from the old text'), findsOneWidget);
    // Nothing runs on its own; the old summary is still there.
    expect(summarizer.calls, 0);
    expect(find.text('Buy milk.'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('empty text cannot be saved', (tester) async {
    await open(tester);
    await startEditing(tester, '   ');

    expect(find.textContaining("can't be empty"), findsOneWidget);
    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Save'),
    );
    expect(save.onPressed, isNull);
    await unmount(tester);
  });

  testWidgets('Undo restores the previous transcript', (tester) async {
    await open(tester);
    await startEditing(tester, 'buy milk tomorrow morning please');
    await tapSave(tester);

    await tester.runAsync(() async {
      await tester.tap(find.text('Undo'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(await storedTranscript(tester), 'buy mlik tomorrow morning please');
    expect(find.textContaining('made from the old text'), findsNothing);
    await unmount(tester);
  });

  testWidgets('Summarize again with the model present runs once', (
    tester,
  ) async {
    await open(tester);
    await startEditing(tester, 'buy milk tomorrow morning please');
    await tapSave(tester);

    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Summarize again'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    // The spinner animates while summarizing, so pumpAndSettle would not end.
    await tester.pump();

    expect(summarizer.calls, 1);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.text('Fresh summary.'), findsOneWidget);
    expect(find.textContaining('made from the old text'), findsNothing);
    await unmount(tester);
  });

  testWidgets(
    'a summary dropped because the note changed is not reported as saved',
    (tester) async {
      await open(tester);
      await startEditing(tester, 'buy milk tomorrow morning please');
      await tapSave(tester);
      // The "Transcript saved" snackbar has an action and stays until
      // dismissed; clear it so the next one shows.
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold)))
          .hideCurrentSnackBar();
      await tester.pumpAndSettle();
      // While the model runs, the transcript changes again.
      final gate = Completer<void>();
      summarizer.duringSummarize = () => gate.future;

      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(FilledButton, 'Summarize again'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await repo.editTranscript(noteId, 'something else entirely now');
        gate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();

      expect(summarizer.calls, 1);
      expect(find.text('Fresh summary.'), findsNothing);
      expect(find.text('Buy milk.'), findsOneWidget);
      expect(find.textContaining('not saved'), findsOneWidget);
      // The prompt stays so the user can retry.
      expect(find.textContaining('made from the old text'), findsOneWidget);
      await unmount(tester);
    },
  );

  testWidgets('without the model the prompt asks before any download', (
    tester,
  ) async {
    summarizer = _FakeSummarizer(ready: false);
    await open(tester);
    await startEditing(tester, 'buy milk tomorrow morning please');
    await tapSave(tester);

    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Summarize again'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(find.text('Download summary model?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(summarizer.calls, 0);
    await unmount(tester);
  });

  testWidgets('leaving with unsaved edits asks first', (tester) async {
    await open(tester);
    await startEditing(tester, 'something else entirely');

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('transcript-editor')), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('transcript-editor')), findsNothing);
    expect(await storedTranscript(tester), 'buy mlik tomorrow morning please');
    await unmount(tester);
  });

  testWidgets('share sends the chosen sections to the share sheet', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byTooltip('Share or copy note'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Transcript'));
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Share'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(shared, hasLength(1));
    expect(shared.single, contains('Summary\nBuy milk.'));
    expect(shared.single, contains('Tasks\n- Buy milk'));
    expect(shared.single, isNot(contains('Transcript')));
    await unmount(tester);
  });

  testWidgets('copy puts the note text on the clipboard', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Share or copy note'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(OutlinedButton, 'Copy'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(clipboard, contains('Transcript\nbuy mlik tomorrow morning please'));
    expect(find.text('Copied'), findsOneWidget);
    await unmount(tester);
  });

  Future<void> openWith(
    WidgetTester tester, {
    String transcript = '',
    String summary = '',
    List<String> tasks = const [],
    ThemeData? theme,
    double textScale = 1,
    String? audio,
  }) async {
    await tester.runAsync(() async {
      noteId = await repo.create(audioPath: audio);
      if (transcript.isNotEmpty) {
        await repo.updateTranscript(noteId, transcript);
      }
      if (summary.isNotEmpty) await repo.saveSummary(noteId, summary, tasks);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          summarizerProvider.overrideWithValue(summarizer),
          playerServiceProvider.overrideWithValue(_FakePlayer()),
        ],
        child: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: MaterialApp(
            theme: theme ?? AppTheme.light,
            home: NoteDetailPage(noteId: noteId),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('summary comes first, then tasks, then the transcript', (
    tester,
  ) async {
    await openWith(
      tester,
      transcript: 'buy milk and call the bank tomorrow morning',
      summary: 'Errands.',
      tasks: ['Buy milk', 'Call the bank'],
    );
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Summary'), lessThan(top('Tasks')));
    expect(top('Tasks'), lessThan(top('Transcript')));
    expect(find.text('\u2022 Buy milk'), findsOneWidget);
    expect(find.text('Summarized on this device'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a note with only a transcript offers to summarize', (
    tester,
  ) async {
    await openWith(tester, transcript: 'just some words that were spoken');
    expect(find.text('No summary yet.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Summarize'), findsOneWidget);
    expect(find.text('Tasks'), findsNothing);
    await unmount(tester);
  });

  testWidgets('a note with no transcript and audio offers to transcribe', (
    tester,
  ) async {
    await openWith(tester, audio: '/tmp/a.wav');
    expect(find.text('No transcript yet.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Transcribe'), findsOneWidget);
    expect(find.byTooltip('Play'), findsOneWidget);
    expect(find.byTooltip('Edit transcript'), findsNothing);
    await tester.tap(find.byTooltip('Play'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Stop'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Urdu text is right-to-left with an Experimental badge', (
    tester,
  ) async {
    const urdu = 'کل دودھ خریدنا ہے';
    await openWith(tester, transcript: urdu);
    final field = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(field.textDirection, TextDirection.rtl);
    expect(field.textAlign, TextAlign.start);
    expect(find.text('Experimental'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('English text has no Experimental badge', (tester) async {
    await openWith(tester, transcript: 'plain english transcript text');
    expect(find.text('Experimental'), findsNothing);
    await unmount(tester);
  });

  testWidgets('200% text scale does not overflow', (tester) async {
    await openWith(
      tester,
      transcript: List.filled(40, 'word').join(' '),
      summary: 'A summary that is long enough to wrap onto several lines.',
      tasks: ['A very long task that wraps ${'again ' * 20}'],
      audio: '/tmp/a.wav',
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('dark theme smoke test', (tester) async {
    await openWith(
      tester,
      transcript: 'dark mode transcript text goes here',
      summary: 'Dark summary.',
      tasks: ['Dark task'],
      theme: AppTheme.dark,
    );
    expect(find.text('Dark summary.'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).colorScheme.brightness,
      Brightness.dark,
    );
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('icon buttons have tooltips', (tester) async {
    await openWith(
      tester,
      transcript: 'something said here',
      audio: '/tmp/a.wav',
    );
    for (final b in tester.widgetList<IconButton>(find.byType(IconButton))) {
      expect(b.tooltip, isNotEmpty);
    }
    // The summary quality choice moved to Settings (feature 2).
    expect(find.byTooltip('Summary quality'), findsNothing);
    await unmount(tester);
  });
}
