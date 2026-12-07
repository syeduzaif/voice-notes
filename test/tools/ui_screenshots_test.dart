// UI screenshot harness. Renders the app's real widgets with the real theme to
// PNG files in docs/design/actual/ so the UI can be reviewed without a phone.
//
//   SCREENSHOTS=1 flutter test --timeout 120s test/tools/ui_screenshots_test.dart
//
// Skipped unless SCREENSHOTS=1, so normal test runs and CI are unaffected.
// Only harmless sample text is used, in in-memory databases.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/first_run/first_run_controller.dart';
import 'package:voice_notes_local/features/first_run/first_run_page.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';
import 'package:voice_notes_local/features/notes/note_sharing.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/notes/ui/delete_note.dart';
import 'package:voice_notes_local/features/notes/ui/note_detail_page.dart';
import 'package:voice_notes_local/features/notes/ui/notes_page.dart';
import 'package:voice_notes_local/features/notes/ui/rename_note_dialog.dart';
import 'package:voice_notes_local/features/notes/ui/share_note_sheet.dart';
import 'package:voice_notes_local/features/recording/audio_services.dart';
import 'package:voice_notes_local/features/recording/playback_controller.dart';
import 'package:voice_notes_local/features/recording/recording_controller.dart';
import 'package:voice_notes_local/features/settings/ui/settings_page.dart';
import 'package:voice_notes_local/features/summarization/summarization_controller.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';
import 'package:voice_notes_local/features/transcription/benchmarks_page.dart';
import 'package:voice_notes_local/features/transcription/model_downloader.dart';
import 'package:voice_notes_local/features/transcription/transcriber.dart';
import 'package:voice_notes_local/features/transcription/transcription_controller.dart';

import '../features/first_run/first_run_fakes.dart';
import 'screenshot_support.dart';

const _urduTitle = 'دودھ اور روٹی خریدنا';
const _urduBody =
    'کل صبح دفتر جانے سے پہلے بچوں کے سکول کی فیس جمع کروانی ہے اور بازار '
    'سے دودھ، انڈے اور روٹی بھی لانی ہے۔';
const _longTitle =
    'Quarterly planning meeting with the whole design and engineering team '
    'about the roadmap for next year';
const _transcript =
    'Okay so tomorrow morning I need to call the dentist to move my '
    'appointment, then pick up the parcel from the post office before noon. '
    'Also remind me to send the draft to Sam and book the train tickets for '
    'the weekend trip.';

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
      const TranscriptionResult(text: '', elapsed: Duration.zero, model: 'x');
}

class _FakeSummarizer implements Summarizer {
  @override
  Future<bool> isReady() async => true;
  @override
  Future<SummaryResult> summarize(String transcript) async =>
      const SummaryResult(
        summary: 'Fresh summary.',
        tasks: ['Fresh task'],
        elapsed: Duration(milliseconds: 10),
        model: 'fake',
        outputChars: 10,
      );
  @override
  Future<void> dispose() async {}
}

class _Recording extends RecordingController {
  @override
  RecordingStatus build() => RecordingStatus.recording;
}

class _SttState extends TranscriptionController {
  _SttState(this.initial);
  final Map<int, TranscriptionStatus> initial;
  @override
  Map<int, TranscriptionStatus> build() => initial;
}

class _SumState extends SummarizationController {
  _SumState(this.initial);
  final Map<int, SummaryStatus> initial;
  @override
  Map<int, SummaryStatus> build() => initial;
}

/// Runs [open] once after the first frame, with a context under the Navigator.
class _Launch extends ConsumerStatefulWidget {
  const _Launch({required this.open, required this.child});
  final void Function(BuildContext context, WidgetRef ref) open;
  final Widget child;
  @override
  ConsumerState<_Launch> createState() => _LaunchState();
}

class _LaunchState extends ConsumerState<_Launch> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => widget.open(context, ref),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

void main() {
  final skip = !screenshotsEnabled;
  late AppDatabase db;
  late NotesRepository repo;
  late Directory tmp;

  setUpAll(() async {
    if (skip) return;
    await loadShotFonts();
    // ignore: avoid_print
    print('Urdu font loaded: $urduFontLoaded');
  });

  setUp(() async {
    if (skip) return;
    db = AppDatabase.inMemory();
    repo = NotesRepository(db);
    tmp = await Directory.systemTemp.createTemp('shots');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          return null;
        });
  });
  tearDown(() async {
    if (skip) return;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    await db.close();
    await tmp.delete(recursive: true);
  });

  List<Override> base() => [
    databaseProvider.overrideWithValue(db),
    recorderServiceProvider.overrideWithValue(_FakeRecorder()),
    playerServiceProvider.overrideWithValue(_FakePlayer()),
    transcriberProvider.overrideWithValue(_NoopTranscriber()),
    summarizerProvider.overrideWithValue(_FakeSummarizer()),
    textSharerProvider.overrideWithValue((text, {subject}) async {}),
  ];

  Future<int> addNote(
    WidgetTester tester, {
    String title = '',
    String transcript = '',
    String summary = '',
    List<String> tasks = const [],
    String? audio,
  }) async => (await tester.runAsync(() async {
    final id = await repo.create(title: title, audioPath: audio);
    if (transcript.isNotEmpty) await repo.updateTranscript(id, transcript);
    if (summary.isNotEmpty) await repo.saveSummary(id, summary, tasks);
    return id;
  }))!;

  /// A fully populated note: summary, tasks (one ticked) and transcript.
  Future<int> richNote(WidgetTester tester, {String? audio}) async {
    final id = await addNote(
      tester,
      transcript: _transcript,
      summary:
          'A to-do list for tomorrow: move the dentist appointment, collect '
          'the parcel before noon, send the draft to Sam and book weekend '
          'train tickets.',
      tasks: [
        'Call the dentist to move the appointment',
        'Pick up the parcel from the post office before noon',
        'Send the draft to Sam',
        'Book the train tickets for the weekend trip',
      ],
      audio: audio,
    );
    await tester.runAsync(() async {
      final n = await (db.select(
        db.notes,
      )..where((t) => t.id.equals(id))).getSingle();
      await repo.setTaskDone(id, 0, true, expected: n.tasks);
    });
    return id;
  }

  Future<void> each(
    WidgetTester tester,
    List<ShotVariant> variants,
    Future<void> Function(ShotVariant v) body,
  ) async {
    for (final v in variants) {
      await body(v);
      await unmountShot(tester);
    }
  }

  // ---------------------------------------------------------------- first run
  group('first run', () {
    List<Override> frOverrides(FakeDownloader d) => [
      databaseProvider.overrideWithValue(db),
      modelDownloaderProvider.overrideWithValue(d),
      modelStoreProvider.overrideWithValue(FakeStore(tmp.path)),
      recorderServiceProvider.overrideWithValue(FakeRecorder()),
    ];

    Future<void> tapKey(WidgetTester tester, String key) async {
      final f = find.byKey(Key(key));
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pump();
    }

    Future<void> toChoice(WidgetTester t) => tapKey(t, 'first-run-continue');

    Future<void> startDownload(WidgetTester t) async {
      await tapKey(t, 'first-run-download');
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await t.pump();
    }

    testWidgets('welcome', skip: skip, (tester) async {
      await each(tester, [lightV, darkV, largeV, smallV], (v) async {
        await pumpShot(
          tester,
          FirstRunPage(onDone: () {}),
          v,
          overrides: frOverrides(FakeDownloader()),
        );
        await capture(tester, 'first-run-1-welcome', v);
      });
    });

    testWidgets('choice', skip: skip, (tester) async {
      await each(tester, [lightV, darkV, largeV, smallV], (v) async {
        await pumpShot(
          tester,
          FirstRunPage(onDone: () {}),
          v,
          overrides: frOverrides(FakeDownloader()),
        );
        await toChoice(tester);
        await tester.pumpAndSettle();
        await capture(tester, 'first-run-2-choice', v);
      });
    });

    testWidgets('download in progress', skip: skip, (tester) async {
      await each(tester, [lightV, darkV, largeV], (v) async {
        final d = FakeDownloader()
          ..script = (uri, onProgress) async {
            if (uri.path.contains('qwen')) {
              onProgress?.call(
                SummaryModel.qwen15.bytes ~/ 2,
                SummaryModel.qwen15.bytes,
              );
              await Completer<void>().future;
            }
          };
        await pumpShot(
          tester,
          FirstRunPage(onDone: () {}),
          v,
          overrides: frOverrides(d),
        );
        await toChoice(tester);
        await tester.pumpAndSettle();
        await startDownload(tester);
        await tester.pump(const Duration(milliseconds: 300));
        await capture(tester, 'first-run-3-download', v);
      });
    });

    testWidgets('download failed', skip: skip, (tester) async {
      await each(tester, [lightV, darkV, largeV], (v) async {
        final d = FakeDownloader()
          ..script = (uri, _) async {
            if (uri.path.contains('qwen')) {
              throw ModelDownloadException(
                'HTTP 503',
                kind: ModelDownloadFailure.network,
              );
            }
          };
        await pumpShot(
          tester,
          FirstRunPage(onDone: () {}),
          v,
          overrides: frOverrides(d),
        );
        await toChoice(tester);
        await tester.pumpAndSettle();
        await startDownload(tester);
        await tester.pump(const Duration(milliseconds: 300));
        await capture(tester, 'first-run-3-download-failed', v);
      });
    });

    testWidgets('microphone', skip: skip, (tester) async {
      await each(tester, [lightV, darkV, largeV], (v) async {
        await pumpShot(
          tester,
          FirstRunPage(onDone: () {}),
          v,
          overrides: frOverrides(FakeDownloader()),
        );
        await toChoice(tester);
        await tester.pumpAndSettle();
        await startDownload(tester);
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pumpAndSettle();
        await capture(tester, 'first-run-4-microphone', v);
      });
    });
  });

  // --------------------------------------------------------------- notes list
  group('notes list', () {
    testWidgets('populated', skip: skip, (tester) async {
      await richNote(tester);
      await addNote(tester, title: _longTitle, transcript: _transcript);
      await addNote(tester, title: _urduTitle, transcript: _urduBody);
      await addNote(
        tester,
        transcript: 'Short quick thought about lunch.',
        summary: 'Lunch plan.',
      );
      final running = await addNote(tester, audio: '/tmp/a.wav');
      final failed = await addNote(tester, audio: '/tmp/b.wav');
      final ov = [
        ...base(),
        transcriptionControllerProvider.overrideWith(
          () => _SttState({
            running: TranscriptionStatus.running,
            failed: TranscriptionStatus.failed,
          }),
        ),
      ];
      await each(tester, [lightV, darkV, largeV, darkLargeV, smallV], (
        v,
      ) async {
        await pumpShot(
          tester,
          const NotesPage(),
          v,
          overrides: ov,
          settle: false,
        );
        await capture(tester, 'notes-populated', v);
      });
    });

    // Clean sample notes for the Play Store screenshots: no errors, no spinner,
    // no other language (the store text says English only).
    testWidgets('clean list for the store', skip: skip, (tester) async {
      Future<void> note(String summary, {List<String> tasks = const []}) =>
          addNote(
            tester,
            transcript: summary,
            summary: summary,
            tasks: tasks,
            audio: '/tmp/${summary.hashCode}.wav',
          );
      await note(
        'Weekend plan. Book the train tickets and pack on Friday evening.',
      );
      await note(
        'Dentist on Friday. Move the appointment and collect the parcel '
        'before noon.',
        tasks: ['Move the appointment', 'Collect the parcel'],
      );
      await note(
        'New route to work. Try it on Thursday and see if it saves ten minutes.',
      );
      await addNote(
        tester,
        transcript: 'Short quick thought about lunch.',
        summary: 'Lunch plan.',
      );
      await note('Gift ideas. A book for Sam and a plant for the new flat.');
      await note('Car insurance. Renew it this week and compare two quotes.');
      await each(tester, [lightV, darkV], (v) async {
        await pumpShot(tester, const NotesPage(), v, overrides: base());
        await capture(tester, 'notes-store', v);
      });
    });

    testWidgets('empty', skip: skip, (tester) async {
      await each(tester, [lightV, darkV, largeV], (v) async {
        await pumpShot(tester, const NotesPage(), v, overrides: base());
        await capture(tester, 'notes-empty', v);
      });
    });

    testWidgets('no search results', skip: skip, (tester) async {
      await richNote(tester);
      await each(tester, [lightV, darkV], (v) async {
        await pumpShot(tester, const NotesPage(), v, overrides: base());
        await tester.enterText(find.byKey(const Key('search-field')), 'zebra');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        await capture(tester, 'notes-no-results', v);
      });
    });

    testWidgets('recording panel', skip: skip, (tester) async {
      await richNote(tester);
      final ov = [
        ...base(),
        recordingControllerProvider.overrideWith(_Recording.new),
      ];
      await each(tester, [lightV, darkV, largeV], (v) async {
        await pumpShot(
          tester,
          const NotesPage(),
          v,
          overrides: ov,
          settle: false,
        );
        await tester.pump(const Duration(seconds: 3));
        await capture(tester, 'notes-recording', v);
      });
    });
  });

  // -------------------------------------------------------------- note screen
  group('note screen', () {
    testWidgets('full note', skip: skip, (tester) async {
      final id = await richNote(tester, audio: '/tmp/a.wav');
      await each(tester, [lightV, darkV, largeV, smallV], (v) async {
        await pumpShot(
          tester,
          NoteDetailPage(noteId: id),
          v,
          overrides: base(),
        );
        await capture(tester, 'note-full', v);
      });
    });

    for (final v in [lightV, darkV, largeV]) {
      testWidgets('editing and stale summary ${v.suffix}', skip: skip, (
        tester,
      ) async {
        final id = await richNote(tester);
        await pumpShot(
          tester,
          NoteDetailPage(noteId: id),
          v,
          overrides: base(),
        );
        await tester.scrollUntilVisible(
          find.byTooltip('Edit transcript'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byTooltip('Edit transcript'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('transcript-editor')),
          '$_transcript And buy stamps.',
        );
        await tester.pump();
        await capture(tester, 'note-editing', v);
        await tester.scrollUntilVisible(
          find.text('Save'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.runAsync(() async {
          await tester.tap(find.text('Save'));
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        await capture(tester, 'note-stale-summary', v);
        await unmountShot(tester);
      });
    }

    testWidgets('error cards', skip: skip, (tester) async {
      final sumFailed = await richNote(tester);
      final sttFailed = await addNote(tester, audio: '/tmp/z.wav');
      final ov = [
        ...base(),
        summarizationControllerProvider.overrideWith(
          () => _SumState({sumFailed: SummaryStatus.failed}),
        ),
        transcriptionControllerProvider.overrideWith(
          () => _SttState({sttFailed: TranscriptionStatus.failed}),
        ),
      ];
      await each(tester, [lightV, darkV, largeV], (v) async {
        await pumpShot(
          tester,
          NoteDetailPage(noteId: sumFailed),
          v,
          overrides: ov,
        );
        await capture(tester, 'note-summary-error', v);
      });
      await each(tester, [lightV, darkV], (v) async {
        await pumpShot(
          tester,
          NoteDetailPage(noteId: sttFailed),
          v,
          overrides: ov,
        );
        await capture(tester, 'note-transcription-error', v);
      });
    });

    testWidgets('urdu note', skip: skip, (tester) async {
      final id = await addNote(
        tester,
        title: _urduTitle,
        transcript: _urduBody,
        summary: 'کل کے کاموں کی فہرست۔',
        tasks: ['ڈاکٹر کو فون کرنا', 'پارسل لینا'],
      );
      await each(tester, [lightV, darkV], (v) async {
        await pumpShot(
          tester,
          NoteDetailPage(noteId: id),
          v,
          overrides: base(),
        );
        await capture(tester, 'note-urdu', v);
      });
    });
  });

  // ------------------------------------------------------ settings, dialogs
  group('settings and overlays', () {
    testWidgets('settings', skip: skip, (tester) async {
      const tall = Size(390, 1500);
      await each(
        tester,
        [
          const ShotVariant('light', size: tall),
          const ShotVariant('dark', brightness: Brightness.dark, size: tall),
          const ShotVariant('light-large', textScale: 2, size: Size(390, 2800)),
        ],
        (v) async {
          await pumpShot(tester, const SettingsPage(), v, overrides: base());
          await capture(tester, 'settings', v);
        },
      );
    });

    testWidgets('share sheet', skip: skip, (tester) async {
      final id = await richNote(tester);
      final note = (await tester.runAsync(
        () => (db.select(db.notes)..where((t) => t.id.equals(id))).getSingle(),
      ))!;
      await each(tester, [lightV, darkV, largeV], (v) async {
        await pumpShot(
          tester,
          _Launch(
            open: (c, _) => showShareNoteSheet(c, note),
            child: NoteDetailPage(noteId: id),
          ),
          v,
          overrides: base(),
        );
        await capture(tester, 'share-sheet', v);
      });
    });

    testWidgets('rename dialog', skip: skip, (tester) async {
      final id = await richNote(tester);
      await each(tester, [lightV, darkV, largeV], (v) async {
        await pumpShot(
          tester,
          _Launch(
            open: (c, _) => showRenameNoteDialog(c, 'Dentist and parcel'),
            child: NoteDetailPage(noteId: id),
          ),
          v,
          overrides: base(),
        );
        await capture(tester, 'rename-dialog', v);
      });
    });

    testWidgets('delete dialog', skip: skip, (tester) async {
      final id = await richNote(tester);
      await each(tester, [lightV, darkV, largeV], (v) async {
        await pumpShot(
          tester,
          _Launch(
            open: (c, ref) => confirmAndDeleteNote(c, ref, id),
            child: NoteDetailPage(noteId: id),
          ),
          v,
          overrides: base(),
        );
        await capture(tester, 'delete-dialog', v);
      });
    });

    testWidgets('benchmarks', skip: skip, (tester) async {
      final id = await richNote(tester);
      await tester.runAsync(() async {
        await repo.addRun(
          noteId: id,
          model: 'base',
          audio: const Duration(seconds: 42),
          elapsed: const Duration(seconds: 17),
        );
        await repo.addRun(
          noteId: id,
          model: 'small',
          audio: const Duration(seconds: 12),
          elapsed: const Duration(seconds: 15),
        );
        await repo.addSummaryRun(
          noteId: id,
          model: 'qwen2.5-1.5b',
          inputChars: 640,
          outputChars: 210,
          elapsed: const Duration(seconds: 23),
        );
      });
      await each(tester, [lightV, darkV], (v) async {
        await pumpShot(tester, const BenchmarksPage(), v, overrides: base());
        await capture(tester, 'benchmarks', v);
      });
    });
  });
}
