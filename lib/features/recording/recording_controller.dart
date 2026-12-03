import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/log.dart';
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
      final allowed = await recorder.hasPermission();
      logd('rec', 'mic permission granted=$allowed');
      if (!allowed) {
        state = RecordingStatus.permissionDenied;
        return;
      }
      final path = await recorder.start();
      logd('rec', 'recording started -> $path');
      state = RecordingStatus.recording;
    } catch (e, st) {
      loge('rec', 'start failed', e, st);
      state = RecordingStatus.failed;
    }
  }

  Future<void> _stop(RecorderService recorder) async {
    try {
      final path = await recorder.stop();
      logd('rec', 'recording stopped path=$path');
      if (path != null) {
        final id = await ref
            .read(notesRepositoryProvider)
            .create(audioPath: path);
        logd('rec', 'note $id saved, starting transcription');
        unawaited(
          ref
              .read(transcriptionControllerProvider.notifier)
              .transcribe(id, path),
        );
      }
      state = RecordingStatus.idle;
    } catch (e, st) {
      loge('rec', 'stop/save failed', e, st);
      state = RecordingStatus.failed;
    }
  }
}

final recordingControllerProvider =
    NotifierProvider<RecordingController, RecordingStatus>(
      RecordingController.new,
    );
