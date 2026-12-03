import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notes/notes_providers.dart';
import '../transcription/transcription_controller.dart';
import 'audio_services.dart';

final recorderServiceProvider = Provider<RecorderService>((ref) {
  final service = DeviceRecorderService();
  ref.onDispose(service.dispose);
  return service;
});

enum RecordingStatus { idle, recording, permissionDenied, failed }

/// Start/stop a recording; stopping saves a note that points at the audio file.
class RecordingController extends Notifier<RecordingStatus> {
  @override
  RecordingStatus build() => RecordingStatus.idle;

  Future<void> toggle() async {
    final recorder = ref.read(recorderServiceProvider);
    if (state == RecordingStatus.recording) {
      await _stop(recorder);
    } else {
      await _start(recorder);
    }
  }

  Future<void> _start(RecorderService recorder) async {
    try {
      if (!await recorder.hasPermission()) {
        state = RecordingStatus.permissionDenied;
        return;
      }
      await recorder.start();
      state = RecordingStatus.recording;
    } catch (_) {
      state = RecordingStatus.failed;
    }
  }

  Future<void> _stop(RecorderService recorder) async {
    try {
      final path = await recorder.stop();
      if (path != null) {
        final id = await ref
            .read(notesRepositoryProvider)
            .create(audioPath: path);
        unawaited(
          ref
              .read(transcriptionControllerProvider.notifier)
              .transcribe(id, path),
        );
      }
      state = RecordingStatus.idle;
    } catch (_) {
      state = RecordingStatus.failed;
    }
  }
}

final recordingControllerProvider =
    NotifierProvider<RecordingController, RecordingStatus>(
      RecordingController.new,
    );
