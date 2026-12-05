import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/recording/audio_services.dart';
import 'package:voice_notes_local/features/recording/playback_controller.dart';
import 'package:voice_notes_local/features/storage/storage_providers.dart';
import 'package:voice_notes_local/features/storage/storage_service.dart';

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

class _Locations implements StorageLocations {
  _Locations(this.root);
  final String root;
  @override
  Future<String> audioDir() async => p.join(root, 'audio');
  @override
  Future<String> databaseDir() async => root;
}

void main() {
  late Directory tmp;
  late AppDatabase db;
  late NotesRepository repo;
  late ProviderContainer c;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('rec_del');
    db = AppDatabase.inMemory();
    repo = NotesRepository(db);
    c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        playerServiceProvider.overrideWithValue(_Player()),
        storageServiceProvider.overrideWithValue(
          StorageService(
            store: FakeStore(p.join(tmp.path, 'models')),
            locations: _Locations(tmp.path),
          ),
        ),
      ],
    );
  });
  tearDown(() async {
    c.dispose();
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  Future<(int, File)> noteWithAudio(String dir) async {
    final f = File(p.join(dir, 'a.wav'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(2048, 1));
    final id = await repo.create(audioPath: f.path);
    await repo.updateTranscript(id, 'buy milk');
    await repo.saveSummary(id, 'Buy milk.', ['Buy milk']);
    return (id, f);
  }

  test(
    'removes the file, clears audioPath, keeps text, summary and tasks',
    () async {
      final (id, file) = await noteWithAudio(p.join(tmp.path, 'audio'));
      final before = (await db.select(db.notes).get()).single;
      expect(await c.read(recordingDeletionProvider).sizeFor(id), 2048);

      expect(await c.read(recordingDeletionProvider).delete(id), isTrue);

      expect(file.existsSync(), isFalse);
      final after = (await db.select(db.notes).get()).single;
      expect(after.audioPath, isNull);
      expect(after.transcript, before.transcript);
      expect(after.summary, before.summary);
      expect(after.tasks, before.tasks);
      expect(await db.select(db.notes).get(), hasLength(1));
      expect(await c.read(recordingDeletionProvider).sizeFor(id), isNull);
      expect(await c.read(recordingDeletionProvider).delete(id), isFalse);
    },
  );

  test('a missing audio file does not crash and is still cleared', () async {
    final (id, file) = await noteWithAudio(p.join(tmp.path, 'audio'));
    file.deleteSync();
    expect(await c.read(recordingDeletionProvider).sizeFor(id), 0);
    expect(await c.read(recordingDeletionProvider).delete(id), isTrue);
    expect((await db.select(db.notes).get()).single.audioPath, isNull);
  });

  test(
    'a file outside the audio folder is never deleted; note unchanged',
    () async {
      final (id, file) = await noteWithAudio(p.join(tmp.path, 'elsewhere'));
      await expectLater(
        c.read(recordingDeletionProvider).delete(id),
        throwsStateError,
      );
      expect(file.existsSync(), isTrue);
      expect((await db.select(db.notes).get()).single.audioPath, file.path);
    },
  );

  test(
    'countNotes ignores deleted notes and counts audio separately',
    () async {
      final (id, _) = await noteWithAudio(p.join(tmp.path, 'audio'));
      await repo.create();
      expect(await repo.countNotes(), 2);
      expect(await repo.countNotes(withAudioOnly: true), 1);
      await repo.deleteNote(id);
      expect(await repo.countNotes(), 1);
      expect(await repo.countNotes(withAudioOnly: true), 0);
    },
  );
}
