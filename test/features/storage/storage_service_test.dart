import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:voice_notes_local/features/first_run/first_run_controller.dart';
import 'package:voice_notes_local/features/storage/storage_service.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import '../first_run/first_run_fakes.dart';

class _Locations implements StorageLocations {
  _Locations(this.root);
  final String root;
  @override
  Future<String> audioDir() async => p.join(root, 'docs', 'audio');
  @override
  Future<String> databaseDir() async => p.join(root, 'docs');
}

void main() {
  late Directory tmp;
  late String models;
  late String audio;
  late String docs;
  late StorageService service;

  Future<File> write(String path, int bytes) async {
    final f = File(path);
    await f.parent.create(recursive: true);
    await f.writeAsBytes(List.filled(bytes, 1));
    return f;
  }

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('storage_test');
    models = p.join(tmp.path, 'models');
    docs = p.join(tmp.path, 'docs');
    audio = p.join(docs, 'audio');
    service = StorageService(
      store: FakeStore(models),
      locations: _Locations(tmp.path),
    );
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<StorageReport> scan() => service.scan(
    selectedSpeech: WhisperModel.tiny,
    noteCount: 3,
    audioNoteCount: 2,
  );

  test('nothing downloaded: zero sizes, every model "not present"', () async {
    final r = await scan();
    expect(r.totalBytes, 0);
    expect(r.models.where((m) => m.present), isEmpty);
    expect(r.models.map((m) => m.id), contains('speech-tiny'));
    expect(r.models.map((m) => m.id), contains('summary-qwen15'));
    expect(r.noteCount, 3);
    expect(r.audioNoteCount, 2);
  });

  test('sizes: models, partial files, recordings, database', () async {
    await write(p.join(models, 'ggml-tiny.bin'), 1000);
    await write(p.join(models, 'ggml-base.bin'), 2000);
    await write(p.join(models, SummaryModel.qwen05.fileName), 5000);
    await write(p.join(models, '${SummaryModel.qwen15.fileName}.part'), 700);
    await write(p.join(audio, 'a.wav'), 300);
    await write(p.join(audio, 'b.wav'), 200);
    await write(p.join(docs, 'voice_notes.sqlite'), 40);
    await write(p.join(docs, 'voice_notes.sqlite-wal'), 2);
    final r = await scan();
    final byId = {for (final m in r.models) m.id: m};
    expect(byId['speech-tiny']!.bytes, 1000);
    expect(byId['speech-base']!.present, isTrue);
    expect(byId['speech-small'], isNull, reason: 'missing and not selected');
    expect(byId['summary-qwen05']!.bytes, 5000);
    expect(byId['summary-qwen15']!.present, isFalse);
    expect(r.partialBytes, 700);
    expect(r.recordingsBytes, 500);
    expect(r.databaseBytes, 42);
    expect(r.modelsBytes, 1000 + 2000 + 5000 + 700);
    expect(r.totalBytes, 8700 + 500 + 42);
  });

  test('deleteModel removes only that model file', () async {
    final tiny = await write(p.join(models, 'ggml-tiny.bin'), 10);
    final quick = await write(p.join(models, SummaryModel.qwen05.fileName), 10);
    final db = await write(p.join(docs, 'voice_notes.sqlite'), 10);
    await service.deleteModel('summary-qwen05');
    expect(quick.existsSync(), isFalse);
    expect(tiny.existsSync(), isTrue);
    expect(db.existsSync(), isTrue);
  });

  test(
    'deleteModel with a missing file is fine; unknown id is refused',
    () async {
      await service.deleteModel('speech-tiny');
      expect(
        () => service.deleteModel('../docs/voice_notes.sqlite'),
        throwsArgumentError,
      );
      expect(() => service.deleteModel('/etc/passwd'), throwsArgumentError);
    },
  );

  test(
    'removePartials deletes .part files and keeps finished models',
    () async {
      final model = await write(p.join(models, 'ggml-tiny.bin'), 10);
      final part = await write(p.join(models, 'x.gguf.part'), 10);
      expect(await service.removePartials(), 1);
      expect(part.existsSync(), isFalse);
      expect(model.existsSync(), isTrue);
    },
  );

  test('deleteRecording: inside the audio folder only', () async {
    final inside = await write(p.join(audio, 'a.wav'), 10);
    final outside = await write(p.join(tmp.path, 'other', 'a.wav'), 10);
    final sneaky = p.join(audio, '..', 'voice_notes.sqlite');
    final db = await write(p.join(docs, 'voice_notes.sqlite'), 10);

    expect(await service.deleteRecording(inside.path), isTrue);
    expect(inside.existsSync(), isFalse);
    expect(await service.deleteRecording(outside.path), isFalse);
    expect(outside.existsSync(), isTrue);
    expect(await service.deleteRecording(sneaky), isFalse);
    expect(db.existsSync(), isTrue);
  });

  test('a recording that is already gone counts as deleted', () async {
    expect(await service.deleteRecording(p.join(audio, 'gone.wav')), isTrue);
    expect(await service.recordingSize(p.join(audio, 'gone.wav')), isNull);
  });
}
