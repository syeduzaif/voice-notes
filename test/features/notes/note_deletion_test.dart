import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/note_deletion.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/notes/ui/delete_note.dart';
import 'package:voice_notes_local/features/recording/audio_services.dart';
import 'package:voice_notes_local/features/recording/playback_controller.dart';

class _Player implements PlayerService {
  final complete = StreamController<void>.broadcast();
  int stops = 0;

  @override
  Future<void> play(String path) async {}

  @override
  Future<void> stop() async => stops++;

  @override
  Stream<void> get onComplete => complete.stream;

  @override
  Future<void> dispose() async => complete.close();
}

void main() {
  late AppDatabase db;
  late _Player player;
  late List<String> removed;
  Object? failWith;
  late ProviderContainer c;

  setUp(() {
    db = AppDatabase.inMemory();
    player = _Player();
    removed = [];
    failWith = null;
    c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        playerServiceProvider.overrideWithValue(player),
        deleteFileProvider.overrideWithValue((path) async {
          if (failWith != null) throw failWith!;
          removed.add(path);
        }),
      ],
    );
  });

  tearDown(() async {
    c.dispose();
    await db.close();
  });

  Future<int> note({String? audio, String text = 'private words'}) async {
    final repo = c.read(notesRepositoryProvider);
    final id = await repo.create(title: 't', audioPath: audio);
    await repo.updateTranscript(id, text);
    return id;
  }

  group('NoteDeletion', () {
    test('erases the note and removes its recording', () async {
      final id = await note(audio: '/a/1.wav');
      await c.read(noteDeletionProvider).delete(id);

      expect(removed, ['/a/1.wav']);
      final row = (await db.select(db.notes).get()).single;
      expect(row.transcript, '');
      expect(row.deletedAt, isNotNull);
    });

    test('does not touch files for a note without a recording', () async {
      final id = await note();
      await c.read(noteDeletionProvider).delete(id);
      expect(removed, isEmpty);
    });

    test('does nothing for a note that does not exist', () async {
      await c.read(noteDeletionProvider).delete(404);
      expect(removed, isEmpty);
    });

    test('stops playback when that recording is playing', () async {
      final id = await note(audio: '/a/1.wav');
      await c.read(playbackControllerProvider.notifier).toggle('/a/1.wav');
      expect(c.read(playbackControllerProvider), '/a/1.wav');

      await c.read(noteDeletionProvider).delete(id);

      expect(player.stops, 1);
      expect(c.read(playbackControllerProvider), isNull);
    });

    test('leaves playback of a different note running', () async {
      final other = await note(audio: '/a/other.wav');
      final id = await note(audio: '/a/1.wav');
      await c.read(playbackControllerProvider.notifier).toggle('/a/other.wav');

      await c.read(noteDeletionProvider).delete(id);

      expect(player.stops, 0);
      expect(c.read(playbackControllerProvider), '/a/other.wav');
      expect(other, isNot(id));
    });

    test('a file that cannot be removed does not undo the delete', () async {
      final id = await note(audio: '/a/1.wav');
      failWith = const FileSystemException('locked');

      await c.read(noteDeletionProvider).delete(id);

      final row = (await db.select(db.notes).get()).single;
      expect(row.transcript, '');
      expect(row.audioPath, isNull);
    });

    test('really deletes the file from disk by default', () async {
      final dir = await Directory.systemTemp.createTemp('del');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/n.wav')..writeAsBytesSync([1, 2, 3]);
      final real = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(player),
        ],
      );
      addTearDown(real.dispose);
      final id = await real
          .read(notesRepositoryProvider)
          .create(audioPath: file.path);

      await real.read(noteDeletionProvider).delete(id);

      expect(file.existsSync(), isFalse);
    });

    test('a recording that is already gone is fine', () async {
      final dir = await Directory.systemTemp.createTemp('del');
      addTearDown(() => dir.delete(recursive: true));
      final real = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(player),
        ],
      );
      addTearDown(real.dispose);
      final id = await real
          .read(notesRepositoryProvider)
          .create(audioPath: '${dir.path}/missing.wav');

      await real.read(noteDeletionProvider).delete(id);

      expect((await db.select(db.notes).get()).single.deletedAt, isNotNull);
    });
  });

  group('delete confirmation', () {
    Future<void> open(WidgetTester tester, int id) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () => confirmAndDeleteNote(context, ref, id),
                  child: const Text('delete'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('delete'));
      await tester.pumpAndSettle();
    }

    testWidgets('warns that it cannot be undone', (tester) async {
      final id = await tester.runAsync(() => note()) as int;
      await open(tester, id);
      expect(find.text('Delete this note?'), findsOneWidget);
      expect(find.textContaining('cannot be recovered'), findsOneWidget);
    });

    testWidgets('says a backup import will not bring the note back', (
      tester,
    ) async {
      final id = await tester.runAsync(() => note()) as int;
      await open(tester, id);
      expect(
        find.textContaining(
          'importing it on this phone will not bring this '
          'note back',
        ),
        findsOneWidget,
      );
    });

    testWidgets('Cancel keeps the note', (tester) async {
      final id = await tester.runAsync(() => note()) as int;
      await open(tester, id);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      final rows = await tester.runAsync(() => db.select(db.notes).get());
      expect(rows!.single.transcript, 'private words');
      expect(rows.single.deletedAt, isNull);
    });

    testWidgets('Delete erases the note and says so', (tester) async {
      final id = await tester.runAsync(() => note(audio: '/a/1.wav')) as int;
      await open(tester, id);

      await tester.tap(find.text('Delete'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      final rows = await tester.runAsync(() => db.select(db.notes).get());
      expect(rows!.single.transcript, '');
      expect(removed, ['/a/1.wav']);
      expect(find.text('Note deleted'), findsOneWidget);
    });
  });
}
