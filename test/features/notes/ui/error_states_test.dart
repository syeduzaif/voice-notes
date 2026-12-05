// Feature 6: failure cards on the note screen and the list row, with fixed
// text, a working Retry and the user's data untouched.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/core/theme/app_theme.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/notes/ui/note_detail_page.dart';
import 'package:voice_notes_local/features/notes/ui/notes_page.dart';
import 'package:voice_notes_local/features/recording/audio_services.dart';
import 'package:voice_notes_local/features/recording/playback_controller.dart';
import 'package:voice_notes_local/features/recording/recording_controller.dart';
import 'package:voice_notes_local/features/summarization/summarization_controller.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';
import 'package:voice_notes_local/features/transcription/transcriber.dart';
import 'package:voice_notes_local/features/transcription/transcription_controller.dart';
import 'package:voice_notes_local/features/transcription/wav_info.dart';

class _Transcriber implements Transcriber {
  /// Each call takes the next outcome: a String result or an Object to throw.
  final outcomes = <Object>[];
  int calls = 0;

  @override
  Future<TranscriptionResult> transcribe(String audioPath) async {
    calls++;
    final next = outcomes.isEmpty ? '' : outcomes.removeAt(0);
    if (next is String) {
      return TranscriptionResult(
        text: next,
        elapsed: const Duration(milliseconds: 5),
        model: 'fake',
      );
    }
    throw next;
  }
}

class _Summarizer implements Summarizer {
  int calls = 0;
  Object? error;
  @override
  Future<bool> isReady() async => true;
  @override
  Future<SummaryResult> summarize(String transcript) async {
    calls++;
    if (error != null) throw error!;
    return const SummaryResult(
      summary: 'Buy milk.',
      tasks: ['Buy milk'],
      elapsed: Duration(milliseconds: 5),
      model: 'fake',
      outputChars: 9,
    );
  }

  @override
  Future<void> dispose() async {}
}

class _Player implements PlayerService {
  @override
  Future<void> play(String path) async {}
  @override
  Future<void> stop() async {}
  @override
  Stream<void> get onComplete => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

class _Recorder implements RecorderService {
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<String> start() async => '/tmp/a.wav';
  @override
  Future<String?> stop() async => null;
  @override
  Future<void> dispose() async {}
}

void main() {
  late AppDatabase db;
  late NotesRepository repo;
  late _Transcriber transcriber;
  late _Summarizer summarizer;
  late Directory tmp;
  late String wav;
  late int noteId;

  setUp(() async {
    db = AppDatabase.inMemory();
    repo = NotesRepository(db);
    transcriber = _Transcriber();
    summarizer = _Summarizer();
    tmp = await Directory.systemTemp.createTemp('err');
    wav = '${tmp.path}/a.wav';
    await File(wav).writeAsBytes(List.filled(kWavHeaderBytes + 3200, 0));
  });
  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  List<Object> overrides() => [
    databaseProvider.overrideWithValue(db),
    transcriberProvider.overrideWithValue(transcriber),
    summarizerProvider.overrideWithValue(summarizer),
    playerServiceProvider.overrideWithValue(_Player()),
    recorderServiceProvider.overrideWithValue(_Recorder()),
  ];

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }

  /// Lets real async work (Drift writes) finish, then redraws.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Opens the note screen and runs a transcription that ends as scripted.
  Future<ProviderContainer> openAfterTranscription(
    WidgetTester tester,
    Object outcome, {
    String? existing,
  }) async {
    transcriber.outcomes.add(outcome);
    await tester.runAsync(() async {
      noteId = await repo.create(audioPath: wav);
      if (existing != null) await repo.updateTranscript(noteId, existing);
    });
    await tester.pumpWidget(
      ProviderScope(
        // ignore: argument_type_not_assignable
        overrides: overrides().cast(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: NoteDetailPage(noteId: noteId),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(NoteDetailPage)),
    );
    await tester.runAsync(
      () => container
          .read(transcriptionControllerProvider.notifier)
          .transcribe(noteId, wav),
    );
    await settle(tester);
    return container;
  }

  Future<Note> storedNote(WidgetTester tester) async =>
      (await tester.runAsync(() => db.select(db.notes).get()))!.single;

  group('transcription failed', () {
    testWidgets('card with fixed text; audio and note are kept', (
      tester,
    ) async {
      await openAfterTranscription(
        tester,
        StateError('/data/user/0/app/files/a.wav is broken'),
      );
      expect(
        find.byKey(const ValueKey('error-transcription-failed')),
        findsOneWidget,
      );
      expect(find.text('Transcription failed'), findsOneWidget);
      expect(find.textContaining('Your recording is safe'), findsOneWidget);
      expect(find.textContaining('/data/user'), findsNothing);
      expect(find.textContaining('StateError'), findsNothing);
      expect(find.byKey(const Key('transcription-retry')), findsOneWidget);
      expect(find.byKey(const Key('transcription-type-it')), findsOneWidget);
      final note = await storedNote(tester);
      expect(note.audioPath, wav);
      expect(File(wav).existsSync(), isTrue);
      await unmount(tester);
    });

    testWidgets('Retry runs the transcriber exactly once more', (tester) async {
      await openAfterTranscription(tester, StateError('x'));
      expect(transcriber.calls, 1);
      transcriber.outcomes.add('buy milk tomorrow');
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('transcription-retry')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await settle(tester);
      expect(transcriber.calls, 2);
      expect(
        find.byKey(const ValueKey('error-transcription-failed')),
        findsNothing,
      );
      expect((await storedNote(tester)).transcript, 'buy milk tomorrow');
      await unmount(tester);
    });

    testWidgets('Type it yourself opens the editor on an empty transcript', (
      tester,
    ) async {
      await openAfterTranscription(tester, StateError('x'));
      await tester.tap(find.byKey(const Key('transcription-type-it')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('transcript-editor')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('transcript-editor')),
        'typed by hand',
      );
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.text('Save'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect((await storedNote(tester)).transcript, 'typed by hand');
      await unmount(tester);
    });
  });

  group('transcription empty', () {
    testWidgets('"No speech was found" with Try again and Type it yourself', (
      tester,
    ) async {
      await openAfterTranscription(tester, '   ');
      expect(
        find.byKey(const ValueKey('error-transcription-empty')),
        findsOneWidget,
      );
      expect(find.text('No speech was found'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Type it yourself'), findsOneWidget);
      final note = await storedNote(tester);
      expect(note.transcript, '');
      expect(note.audioPath, wav);
      // No timing row for a result that stored nothing.
      expect(
        await tester.runAsync(() => db.select(db.transcriptionRuns).get()),
        isEmpty,
      );
      await unmount(tester);
    });

    testWidgets('Try again calls the transcriber once more', (tester) async {
      await openAfterTranscription(tester, '');
      transcriber.outcomes.add('hello there');
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('transcription-retry')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await settle(tester);
      expect(transcriber.calls, 2);
      expect((await storedNote(tester)).transcript, 'hello there');
      await unmount(tester);
    });
  });

  group('summary failed', () {
    testWidgets('card shown, transcript never changes, Retry runs once', (
      tester,
    ) async {
      const text = 'buy milk tomorrow morning please and call the dentist';
      await tester.runAsync(() async {
        noteId = await repo.create();
        await repo.updateTranscript(noteId, text);
      });
      summarizer.error = StateError('/models/qwen.gguf missing');
      await tester.pumpWidget(
        ProviderScope(
          // ignore: argument_type_not_assignable
          overrides: overrides().cast(),
          child: MaterialApp(
            theme: AppTheme.light,
            home: NoteDetailPage(noteId: noteId),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(FilledButton, 'Summarize'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await settle(tester);
      expect(
        find.byKey(const ValueKey('error-summary-failed')),
        findsOneWidget,
      );
      expect(find.text('The summary did not finish'), findsOneWidget);
      expect(find.textContaining('/models'), findsNothing);
      expect((await storedNote(tester)).transcript, text);

      final before = summarizer.calls;
      summarizer.error = null;
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('summary-retry')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await settle(tester);
      expect(summarizer.calls, before + 1);
      final note = await storedNote(tester);
      expect(note.transcript, text, reason: 'Retry never touches the text');
      expect(note.summary, 'Buy milk.');
      await unmount(tester);
    });
  });

  group('notes list row', () {
    Future<void> pumpList(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          // ignore: argument_type_not_assignable
          overrides: overrides().cast(),
          child: MaterialApp(theme: AppTheme.light, home: const NotesPage()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('failed and empty transcriptions say what to do', (
      tester,
    ) async {
      await tester.runAsync(() async {
        noteId = await repo.create(audioPath: wav);
      });
      await pumpList(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(NotesPage)),
      );
      transcriber.outcomes.add(StateError('x'));
      await tester.runAsync(
        () => container
            .read(transcriptionControllerProvider.notifier)
            .transcribe(noteId, wav),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Transcription failed'), findsOneWidget);
      expect(find.textContaining('Open the note to retry'), findsOneWidget);

      transcriber.outcomes.add('');
      await tester.runAsync(
        () => container
            .read(transcriptionControllerProvider.notifier)
            .transcribe(noteId, wav),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('No speech was found'), findsOneWidget);
      await unmount(tester);
    });
  });
}
