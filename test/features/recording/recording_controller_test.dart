import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/recording/audio_services.dart';
import 'package:voice_notes_local/features/recording/recording_controller.dart';
import 'package:voice_notes_local/features/transcription/transcriber.dart';
import 'package:voice_notes_local/features/transcription/transcription_controller.dart';

class NoopTranscriber implements Transcriber {
  @override
  Future<TranscriptionResult> transcribe(String audioPath) async =>
      const TranscriptionResult(
        text: 'hi',
        elapsed: Duration(milliseconds: 10),
        model: 'fake',
      );
}

class FakeRecorder implements RecorderService {
  FakeRecorder({this.permitted = true, this.stopResult = '/tmp/a.wav'});

  final bool permitted;
  final String? stopResult;
  bool started = false;

  @override
  Future<bool> hasPermission() async => permitted;

  @override
  Future<String> start() async {
    started = true;
    return '/tmp/a.wav';
  }

  @override
  Future<String?> stop() async => stopResult;

  @override
  Future<void> dispose() async {}
}

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.inMemory());
  tearDown(() => db.close());

  ProviderContainer containerWith(FakeRecorder recorder) {
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        recorderServiceProvider.overrideWithValue(recorder),
        transcriberProvider.overrideWithValue(NoopTranscriber()),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('start then stop saves a note with the audio path', () async {
    final recorder = FakeRecorder();
    final c = containerWith(recorder);
    final ctrl = c.read(recordingControllerProvider.notifier);

    await ctrl.toggle();
    expect(c.read(recordingControllerProvider), RecordingStatus.recording);
    expect(recorder.started, isTrue);

    await ctrl.toggle();
    expect(c.read(recordingControllerProvider), RecordingStatus.idle);
    final notes = await db.select(db.notes).get();
    expect(notes.single.audioPath, '/tmp/a.wav');
  });

  test('denied permission does not start recording', () async {
    final recorder = FakeRecorder(permitted: false);
    final c = containerWith(recorder);

    await c.read(recordingControllerProvider.notifier).toggle();

    expect(
      c.read(recordingControllerProvider),
      RecordingStatus.permissionDenied,
    );
    expect(recorder.started, isFalse);
  });

  test('stopping with no file saves nothing', () async {
    final c = containerWith(FakeRecorder(stopResult: null));
    final ctrl = c.read(recordingControllerProvider.notifier);

    await ctrl.toggle();
    await ctrl.toggle();

    expect(await db.select(db.notes).get(), isEmpty);
  });
}
