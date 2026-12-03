import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'audio_services.dart';

final playerServiceProvider = Provider<PlayerService>((ref) {
  final service = DevicePlayerService();
  ref.onDispose(service.dispose);
  return service;
});

/// Path of the note currently playing, or null.
class PlaybackController extends Notifier<String?> {
  StreamSubscription<void>? _sub;

  @override
  String? build() {
    final player = ref.watch(playerServiceProvider);
    _sub = player.onComplete.listen((_) => state = null);
    ref.onDispose(() => _sub?.cancel());
    return null;
  }

  Future<void> toggle(String path) async {
    final player = ref.read(playerServiceProvider);
    if (state == path) {
      await player.stop();
      state = null;
      return;
    }
    await player.play(path);
    state = path;
  }
}

final playbackControllerProvider =
    NotifierProvider<PlaybackController, String?>(PlaybackController.new);
