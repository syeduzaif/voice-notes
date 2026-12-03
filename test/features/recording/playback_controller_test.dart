import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/recording/audio_services.dart';
import 'package:voice_notes_local/features/recording/playback_controller.dart';

class FakePlayer implements PlayerService {
  final complete = StreamController<void>.broadcast();
  final played = <String>[];
  int stops = 0;

  @override
  Future<void> play(String path) async => played.add(path);

  @override
  Future<void> stop() async => stops++;

  @override
  Stream<void> get onComplete => complete.stream;

  @override
  Future<void> dispose() async => complete.close();
}

void main() {
  late FakePlayer player;
  late ProviderContainer c;

  setUp(() {
    player = FakePlayer();
    c = ProviderContainer(
      overrides: [playerServiceProvider.overrideWithValue(player)],
    );
    addTearDown(c.dispose);
  });

  test('toggle plays, then stops the same note', () async {
    final ctrl = c.read(playbackControllerProvider.notifier);
    await ctrl.toggle('/a.wav');
    expect(c.read(playbackControllerProvider), '/a.wav');

    await ctrl.toggle('/a.wav');
    expect(c.read(playbackControllerProvider), isNull);
    expect(player.stops, 1);
  });

  test('playing another note switches to it', () async {
    final ctrl = c.read(playbackControllerProvider.notifier);
    await ctrl.toggle('/a.wav');
    await ctrl.toggle('/b.wav');
    expect(c.read(playbackControllerProvider), '/b.wav');
    expect(player.played, ['/a.wav', '/b.wav']);
  });

  test('state clears when playback completes', () async {
    final ctrl = c.read(playbackControllerProvider.notifier);
    await ctrl.toggle('/a.wav');
    player.complete.add(null);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(playbackControllerProvider), isNull);
  });
}
