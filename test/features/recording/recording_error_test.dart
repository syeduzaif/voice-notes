import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/core/theme/app_theme.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/notes/ui/notes_page.dart';
import 'package:voice_notes_local/features/recording/audio_services.dart';
import 'package:voice_notes_local/features/recording/playback_controller.dart';
import 'package:voice_notes_local/features/recording/recording_controller.dart';

class _Recorder implements RecorderService {
  bool permitted = false;
  bool startThrows = false;
  int permissionAsks = 0;
  int starts = 0;

  @override
  Future<bool> hasPermission() async {
    permissionAsks++;
    return permitted;
  }

  @override
  Future<String> start() async {
    if (startThrows) throw StateError('/data/user/0/secret/path busy');
    starts++;
    return '/tmp/a.wav';
  }

  @override
  Future<String?> stop() async => null;

  @override
  Future<void> dispose() async {}
}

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

void main() {
  late AppDatabase db;
  late _Recorder recorder;

  setUp(() {
    db = AppDatabase.inMemory();
    recorder = _Recorder();
  });
  tearDown(() => db.close());

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          recorderServiceProvider.overrideWithValue(recorder),
          playerServiceProvider.overrideWithValue(_Player()),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const NotesPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }

  Future<void> tapRecordFab(WidgetTester tester) async {
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
  }

  testWidgets('denied microphone: card in a sheet, no recording starts', (
    tester,
  ) async {
    await pumpPage(tester);
    await tapRecordFab(tester);
    expect(find.byKey(const ValueKey('error-mic-off')), findsOneWidget);
    expect(find.text('Microphone is off'), findsOneWidget);
    // How to turn it on, as text.
    expect(find.textContaining('Settings'), findsOneWidget);
    expect(find.textContaining('Permissions'), findsOneWidget);
    expect(find.byKey(const Key('recording-error-retry')), findsOneWidget);
    expect(find.text('Allow microphone'), findsOneWidget);
    expect(recorder.starts, 0);
    expect(find.byKey(const Key('recording-panel')), findsNothing);
    await unmount(tester);
  });

  testWidgets('Allow microphone asks again and records once granted', (
    tester,
  ) async {
    await pumpPage(tester);
    await tapRecordFab(tester);
    recorder.permitted = true;
    await tester.tap(find.byKey(const Key('recording-error-retry')));
    // The recording panel animates forever: no pumpAndSettle once it shows.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(recorder.permissionAsks, 2);
    expect(recorder.starts, 1);
    expect(find.byKey(const ValueKey('error-mic-off')), findsNothing);
    expect(find.byKey(const Key('recording-panel')), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a second refusal shows the card again; Close dismisses it', (
    tester,
  ) async {
    await pumpPage(tester);
    await tapRecordFab(tester);
    await tester.tap(find.byKey(const Key('recording-error-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('error-mic-off')), findsNothing);
    await tapRecordFab(tester);
    expect(find.byKey(const ValueKey('error-mic-off')), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('recording that fails to start: fixed text, Retry works', (
    tester,
  ) async {
    recorder
      ..permitted = true
      ..startThrows = true;
    await pumpPage(tester);
    await tapRecordFab(tester);
    expect(
      find.byKey(const ValueKey('error-recording-failed')),
      findsOneWidget,
    );
    expect(find.text('Could not start recording'), findsOneWidget);
    expect(find.textContaining('secret'), findsNothing);
    expect(find.textContaining('StateError'), findsNothing);
    recorder.startThrows = false;
    await tester.tap(find.byKey(const Key('recording-error-retry')));
    // The recording panel animates forever: no pumpAndSettle once it shows.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(recorder.starts, 1);
    expect(find.byKey(const Key('recording-panel')), findsOneWidget);
    await unmount(tester);
  });
}
