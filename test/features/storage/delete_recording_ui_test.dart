import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/notes/ui/note_detail_page.dart';
import 'package:voice_notes_local/features/recording/audio_services.dart';
import 'package:voice_notes_local/features/recording/playback_controller.dart';
import 'package:voice_notes_local/features/storage/storage_providers.dart';
import 'package:voice_notes_local/features/storage/storage_service.dart';
import 'package:voice_notes_local/features/summarization/summarization_controller.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';

import '../first_run/first_run_fakes.dart';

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

class _Summarizer implements Summarizer {
  @override
  Future<bool> isReady() async => true;
  @override
  Future<SummaryResult> summarize(String t) => throw UnimplementedError();
  @override
  Future<void> dispose() async {}
}

class _Loc implements StorageLocations {
  @override
  Future<String> audioDir() async => '/none/audio';
  @override
  Future<String> databaseDir() async => '/none';
}

class _Service extends StorageService {
  _Service() : super(store: FakeStore('/none'), locations: _Loc());
  final deleted = <String>[];
  Object? failWith;

  @override
  Future<int?> recordingSize(String path) async => 3984588;

  @override
  Future<bool> deleteRecording(String path) async {
    if (failWith != null) throw failWith!;
    deleted.add(path);
    return true;
  }
}

void main() {
  late AppDatabase db;
  late NotesRepository repo;
  late _Service service;

  setUp(() {
    db = AppDatabase.inMemory();
    repo = NotesRepository(db);
    service = _Service();
  });
  tearDown(() => db.close());

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }

  Future<int> open(
    WidgetTester tester, {
    String transcript = 'buy milk',
  }) async {
    late int id;
    await tester.runAsync(() async {
      id = await repo.create(audioPath: '/none/audio/a.wav');
      if (transcript.isNotEmpty) await repo.updateTranscript(id, transcript);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(_Player()),
          summarizerProvider.overrideWithValue(_Summarizer()),
          storageServiceProvider.overrideWithValue(service),
        ],
        child: MaterialApp(home: NoteDetailPage(noteId: id)),
      ),
    );
    await tester.pumpAndSettle();
    return id;
  }

  Future<String?> storedAudio(WidgetTester tester) async =>
      (await tester.runAsync(() => db.select(db.notes).get()))!
          .single
          .audioPath;

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('note-menu')));
    await tester.pumpAndSettle();
  }

  testWidgets('Cancel deletes nothing', (tester) async {
    await open(tester);
    await openMenu(tester);
    await tester.tap(find.text('Delete recording only'));
    await tester.pumpAndSettle();
    expect(find.text('Delete the recording?'), findsOneWidget);
    expect(find.textContaining('The text stays'), findsOneWidget);
    expect(find.textContaining('3.8 MB'), findsOneWidget);
    await tester.tap(find.byKey(const Key('delete-recording-cancel')));
    await tester.pumpAndSettle();
    expect(service.deleted, isEmpty);
    expect(await storedAudio(tester), '/none/audio/a.wav');
    await unmount(tester);
  });

  testWidgets('Delete removes the audio, keeps the text, hides the player', (
    tester,
  ) async {
    await open(tester);
    expect(find.byTooltip('Play'), findsOneWidget);
    await openMenu(tester);
    await tester.tap(find.text('Delete recording only'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-recording-confirm')));
    await tester.pumpAndSettle();
    expect(service.deleted, ['/none/audio/a.wav']);
    expect(await storedAudio(tester), isNull);
    expect(find.text('buy milk'), findsWidgets);
    expect(find.byTooltip('Play'), findsNothing);
    expect(find.byKey(const Key('note-menu')), findsNothing);
    expect(find.text('Recording deleted. The text is kept.'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a failure shows fixed text and keeps the recording', (
    tester,
  ) async {
    service.failWith = Exception('/private/var/secret.wav');
    await open(tester);
    await openMenu(tester);
    await tester.tap(find.text('Delete recording only'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-recording-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Could not delete the recording'), findsOneWidget);
    expect(find.textContaining('secret'), findsNothing);
    expect(await storedAudio(tester), '/none/audio/a.wav');
    await tester.tap(find.byKey(const Key('error-dialog-ok')));
    await tester.pumpAndSettle();
    await unmount(tester);
  });

  testWidgets('with no transcript there is no text to keep: item disabled', (
    tester,
  ) async {
    await open(tester, transcript: '');
    await openMenu(tester);
    final item = tester.widget<PopupMenuItem<String>>(
      find.byKey(const Key('delete-recording')),
    );
    expect(item.enabled, isFalse);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await unmount(tester);
  });
}
