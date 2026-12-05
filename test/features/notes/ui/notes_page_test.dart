import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/app.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/core/theme/app_theme.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/notes/ui/notes_page.dart';
import 'package:voice_notes_local/features/recording/audio_services.dart';
import 'package:voice_notes_local/features/recording/playback_controller.dart';
import 'package:voice_notes_local/features/recording/recording_controller.dart';
import 'package:voice_notes_local/features/transcription/transcriber.dart';
import 'package:voice_notes_local/features/transcription/transcription_controller.dart';

class _FakeRecorder implements RecorderService {
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<String> start() async => '/tmp/a.wav';
  @override
  Future<String?> stop() async => null;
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

class _NoopTranscriber implements Transcriber {
  @override
  Future<TranscriptionResult> transcribe(String audioPath) async =>
      const TranscriptionResult(
        text: '',
        elapsed: Duration.zero,
        model: 'fake',
      );
}

void main() {
  late AppDatabase db;
  late NotesRepository repo;

  setUp(() {
    db = AppDatabase.inMemory();
    repo = NotesRepository(db);
  });
  tearDown(() => db.close());

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }

  Future<int> addNote(
    WidgetTester tester, {
    String transcript = '',
    String summary = '',
    String title = '',
    String? audio,
  }) async {
    return (await tester.runAsync(() async {
      final id = await repo.create(title: title, audioPath: audio);
      if (transcript.isNotEmpty) await repo.updateTranscript(id, transcript);
      if (summary.isNotEmpty) await repo.saveSummary(id, summary, const []);
      return id;
    }))!;
  }

  List<Override> overrides() => [
    databaseProvider.overrideWithValue(db),
    recorderServiceProvider.overrideWithValue(_FakeRecorder()),
    playerServiceProvider.overrideWithValue(_FakePlayer()),
    transcriberProvider.overrideWithValue(_NoopTranscriber()),
  ];

  Future<void> pumpPage(
    WidgetTester tester, {
    ThemeData? theme,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(),
        child: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: MaterialApp(
            theme: theme ?? AppTheme.light,
            home: const NotesPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('no notes: empty state with a Record call to action', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(find.byKey(const Key('empty-notes')), findsOneWidget);
    expect(find.text('No notes yet'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('empty-notes')),
        matching: find.widgetWithText(FilledButton, 'Record'),
      ),
      findsOneWidget,
    );
    // The search field is still there, in the body.
    expect(find.byKey(const Key('search-field')), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a preview that only repeats the derived title is hidden', (
    tester,
  ) async {
    await addNote(tester, transcript: 'uh', summary: 'Lunch plan.');
    await pumpPage(tester);
    expect(find.text('Lunch plan'), findsOneWidget);
    expect(find.text('Lunch plan.'), findsNothing);
    await unmount(tester);
  });

  testWidgets('rows show derived title, date and a preview', (tester) async {
    await addNote(
      tester,
      transcript: 'Call the bank about the card. Then book the dentist.',
    );
    await addNote(tester, transcript: 'uh', summary: 'Plan the trip.');
    await pumpPage(tester);
    expect(find.text('Call the bank about the card'), findsOneWidget);
    expect(find.text('Plan the trip'), findsOneWidget);
    expect(
      find.text('Call the bank about the card. Then book the dentist.'),
      findsOneWidget,
    );
    expect(find.textContaining('Today'), findsNWidgets(2));
    expect(find.text('All notes stay on this device'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('search field lives in the list body, not the app bar', (
    tester,
  ) async {
    await addNote(tester, transcript: 'milk and eggs');
    await pumpPage(tester);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byKey(const Key('search-field')),
      ),
      findsNothing,
    );
    expect(find.byTooltip('Clear search'), findsNothing);
    await tester.enterText(find.byKey(const Key('search-field')), 'xyzzy');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('empty-search')), findsOneWidget);
    expect(find.textContaining('xyzzy'), findsWidgets);
    expect(find.text('No notes match'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Clear search'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('empty-search')), findsNothing);
    expect(find.text('milk and eggs'), findsWidgets);
    final field = tester.widget<TextField>(
      find.byKey(const Key('search-field')),
    );
    expect(field.controller!.text, isEmpty);
    await unmount(tester);
  });

  testWidgets('search finds a note and the clear icon resets it', (
    tester,
  ) async {
    await addNote(tester, transcript: 'milk and eggs');
    await addNote(tester, transcript: 'dentist on friday');
    await pumpPage(tester);
    await tester.enterText(find.byKey(const Key('search-field')), 'dentist');
    await tester.pumpAndSettle();
    expect(find.text('milk and eggs'), findsNothing);
    expect(find.text('dentist on friday'), findsWidgets);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('milk and eggs'), findsWidgets);
    await unmount(tester);
  });

  testWidgets('a long search query is truncated in the empty state', (
    tester,
  ) async {
    await pumpPage(tester);
    final q = 'q' * 80;
    await tester.enterText(find.byKey(const Key('search-field')), q);
    await tester.pumpAndSettle();
    final empty = find.byKey(const Key('empty-search'));
    expect(
      find.descendant(of: empty, matching: find.textContaining(q)),
      findsNothing,
    );
    expect(
      find.descendant(
        of: empty,
        matching: find.textContaining('${'q' * 40}...'),
      ),
      findsOneWidget,
    );
    await unmount(tester);
  });

  testWidgets('a 100 character title and Urdu render at 200% text', (
    tester,
  ) async {
    final longTitle = List.filled(20, 'word').join(' ');
    await addNote(tester, transcript: '$longTitle ${'x' * 40}');
    await addNote(tester, transcript: 'کل دودھ خریدنا ہے اور انڈے بھی');
    await pumpPage(tester, textScale: 2);
    expect(tester.takeException(), isNull);
    expect(find.textContaining('word word'), findsWidgets);
    final urdu = tester.widget<Text>(
      find.text('کل دودھ خریدنا ہے اور انڈے بھی').first,
    );
    expect(urdu.textDirection, TextDirection.rtl);
    await unmount(tester);
  });

  testWidgets('long title is one line with an ellipsis', (tester) async {
    final title = 'a' * 100;
    await addNote(tester, title: title);
    await pumpPage(tester, textScale: 2);
    expect(tester.takeException(), isNull);
    final text = tester.widget<Text>(find.text(title));
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    await unmount(tester);
  });

  testWidgets('a note with audio shows a play button with a tooltip', (
    tester,
  ) async {
    await addNote(
      tester,
      transcript: 'hello there friend',
      audio: '/tmp/a.wav',
    );
    await pumpPage(tester);
    expect(
      find.byTooltip('Play recording: hello there friend'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Play recording: hello there friend'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Stop playback'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets(
    'each row names its own recording, and the search field has a name',
    (tester) async {
      final handle = tester.ensureSemantics();
      await addNote(tester, transcript: 'first note here', audio: '/tmp/a.wav');
      await addNote(
        tester,
        transcript: 'second note here',
        audio: '/tmp/b.wav',
      );
      await pumpPage(tester);
      // Two rows must not both announce just "Play".
      expect(find.byTooltip('Play recording: first note here'), findsOneWidget);
      expect(
        find.byTooltip('Play recording: second note here'),
        findsOneWidget,
      );
      expect(find.byTooltip('Play'), findsNothing);
      expect(
        tester.getSemantics(find.byKey(const Key('search-field'))).label,
        contains('Search notes'),
      );
      handle.dispose();
      await unmount(tester);
    },
  );

  testWidgets('every icon button has a tooltip and is exposed to semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await addNote(
      tester,
      transcript: 'hello there friend',
      audio: '/tmp/a.wav',
    );
    await pumpPage(tester);
    await tester.enterText(find.byKey(const Key('search-field')), 'hello');
    await tester.pumpAndSettle();
    for (final b in tester.widgetList<IconButton>(find.byType(IconButton))) {
      expect(b.tooltip, isNotEmpty);
    }
    for (final b in tester.widgetList<PopupMenuButton<dynamic>>(
      find.byWidgetPredicate((w) => w is PopupMenuButton),
    )) {
      expect(b.tooltip, isNotEmpty);
    }
    expect(
      tester.getSemantics(find.byTooltip('Clear search')).tooltip,
      'Clear search',
    );
    handle.dispose();
    await unmount(tester);
  });

  testWidgets('the app bar has one Settings button that opens Settings', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(find.byTooltip('Whisper model'), findsNothing);
    expect(find.byTooltip('More'), findsNothing);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('recording shows the panel with a Stop button, Stop hides it', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(find.byKey(const Key('recording-panel')), findsNothing);
    await tester.tap(find.widgetWithText(FloatingActionButton, 'Record'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('recording-panel')), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byKey(const Key('recording-timer')), findsOneWidget);

    await tester.tap(find.byKey(const Key('recording-stop')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('recording-panel')), findsNothing);
    expect(find.widgetWithText(FloatingActionButton, 'Record'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('dark theme smoke test with notes', (tester) async {
    await addNote(tester, transcript: 'dark mode note about milk');
    await pumpPage(tester, theme: AppTheme.dark);
    expect(find.text('dark mode note about milk'), findsWidgets);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, isNull);
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).colorScheme.brightness,
      Brightness.dark,
    );
    await unmount(tester);
  });

  testWidgets('dark theme smoke test with the empty state', (tester) async {
    await pumpPage(tester, theme: AppTheme.dark);
    expect(find.byKey(const Key('empty-notes')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('the app follows the system brightness', (tester) async {
    Future<Brightness> brightnessUnder(Brightness platform) async {
      tester.platformDispatcher.platformBrightnessTestValue = platform;
      await tester.pumpWidget(
        ProviderScope(overrides: overrides(), child: const VoiceNotesApp()),
      );
      await tester.pumpAndSettle();
      final b = Theme.of(tester.element(find.byType(Scaffold)))
          .colorScheme
          .brightness;
      await unmount(tester);
      return b;
    }

    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final light = await brightnessUnder(Brightness.light);
    final dark = await brightnessUnder(Brightness.dark);
    expect(light, Brightness.light);
    expect(dark, Brightness.dark);
  });

  testWidgets('theme mode of VoiceNotesApp is system', (tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: overrides(), child: const VoiceNotesApp()),
    );
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.system);
    expect(app.theme, AppTheme.light);
    expect(app.darkTheme, AppTheme.dark);
    await unmount(tester);
  });
}
