import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/core/theme/app_theme.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/storage/storage_providers.dart';
import 'package:voice_notes_local/features/storage/storage_service.dart';
import 'package:voice_notes_local/features/storage/ui/storage_page.dart';
import 'package:voice_notes_local/features/summarization/summarization_controller.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';

import '../first_run/first_run_fakes.dart';

const _mb = 1024 * 1024;

class _FakeService extends StorageService {
  _FakeService() : super(store: FakeStore('/none'), locations: _Loc());

  final deleted = <String>[];
  var partsRemoved = 0;
  Object? failWith;
  var models = <String, int>{
    'speech-tiny': 74 * _mb,
    'summary-qwen15': 1066 * _mb,
  };
  var partial = 5 * _mb;

  StorageReport get report => StorageReport(
    models: [
      for (final id in ['speech-tiny', 'summary-qwen05', 'summary-qwen15'])
        ModelFile(
          id: id,
          label: switch (id) {
            'speech-tiny' => 'Speech model',
            'summary-qwen05' => 'Summary: Quick',
            _ => 'Summary: Better',
          },
          bytes: models[id] ?? 0,
          present: models.containsKey(id),
          isSpeech: id.startsWith('speech'),
        ),
    ],
    partialBytes: partial,
    recordingsBytes: 84 * _mb,
    databaseBytes: 2 * _mb,
    noteCount: 12,
    audioNoteCount: 3,
  );

  @override
  Future<void> deleteModel(String id) async {
    if (failWith != null) throw failWith!;
    deleted.add(id);
    models.remove(id);
  }

  @override
  Future<int> removePartials() async {
    partsRemoved++;
    partial = 0;
    return 1;
  }
}

class _Loc implements StorageLocations {
  @override
  Future<String> audioDir() async => '/none/audio';
  @override
  Future<String> databaseDir() async => '/none';
}

class _Summarizer implements Summarizer {
  @override
  Future<bool> isReady() async => false;
  @override
  Future<SummaryResult> summarize(String t) => throw UnimplementedError();
  @override
  Future<void> dispose() async {}
}

void main() {
  late _FakeService service;
  late AppDatabase db;
  var summarizerBuilds = 0;

  setUp(() {
    service = _FakeService();
    summarizerBuilds = 0;
    db = AppDatabase.inMemory();
  });
  tearDown(() => db.close());

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    double textScale = 1,
    Future<StorageReport> Function()? report,
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        storageServiceProvider.overrideWithValue(service),
        storageReportProvider.overrideWith(
          (ref) => report != null ? report() : Future.value(service.report),
        ),
        summarizerProvider.overrideWith((ref) {
          summarizerBuilds++;
          return _Summarizer();
        }),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const StoragePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('shows the total, sizes, states and counts', (tester) async {
    await pump(tester);
    expect(find.text('1.2 GB'), findsOneWidget); // total
    expect(find.text('Speech model'), findsOneWidget);
    expect(find.textContaining('74 MB. Downloaded'), findsOneWidget);
    expect(find.textContaining('1.0 GB. Downloaded'), findsOneWidget);
    expect(find.textContaining('Not downloaded'), findsOneWidget);
    expect(
      find.byKey(const Key('storage-delete-summary-qwen05')),
      findsNothing,
    );
    expect(find.text('Unfinished download'), findsOneWidget);
    expect(find.textContaining('84 MB. 3 notes have audio'), findsOneWidget);
    expect(find.textContaining('12 notes'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('delete asks first and Cancel deletes nothing', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('storage-delete-summary-qwen15')));
    await tester.pumpAndSettle();
    expect(find.text('Delete Summary: Better?'), findsOneWidget);
    expect(find.textContaining('This frees 1.0 GB'), findsOneWidget);
    expect(find.textContaining('Your notes are not affected'), findsOneWidget);
    await tester.tap(find.byKey(const Key('storage-cancel')));
    await tester.pumpAndSettle();
    expect(service.deleted, isEmpty);
    await unmount(tester);
  });

  testWidgets('Delete removes the model and the row says Not downloaded', (
    tester,
  ) async {
    final c = await pump(tester);
    c.read(summarizerProvider);
    expect(summarizerBuilds, 1);
    await tester.tap(find.byKey(const Key('storage-delete-summary-qwen15')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('storage-confirm')));
    await tester.pumpAndSettle();
    expect(service.deleted, ['summary-qwen15']);
    expect(
      find.byKey(const Key('storage-delete-summary-qwen15')),
      findsNothing,
    );
    expect(find.textContaining('Not downloaded'), findsNWidgets(2));
    // The summarizer is rebuilt so the next summary re-checks the file.
    c.read(summarizerProvider);
    expect(summarizerBuilds, 2);
    await unmount(tester);
  });

  testWidgets('delete is disabled while a summary runs', (tester) async {
    final c = await pump(tester);
    final sub = c.listen(summarizationControllerProvider, (_, _) {});
    addTearDown(sub.close);
    // Reach into the notifier state through a status the controller exposes.
    c.read(summarizationControllerProvider.notifier).state = {
      1: SummaryStatus.running,
    };
    await tester.pumpAndSettle();
    final button = tester.widget<TextButton>(
      find.byKey(const Key('storage-delete-summary-qwen15')),
    );
    expect(button.onPressed, isNull);
    expect(
      find.textContaining('In use. Try again when it finishes.'),
      findsWidgets,
    );
    expect(service.deleted, isEmpty);
    await unmount(tester);
  });

  testWidgets('unfinished download can be removed', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('storage-remove-parts')));
    await tester.pumpAndSettle();
    expect(service.partsRemoved, 1);
    expect(find.text('Unfinished download'), findsNothing);
    await unmount(tester);
  });

  testWidgets('a failed delete shows fixed text, never the exception', (
    tester,
  ) async {
    service.failWith = Exception('/data/user/0/secret/path denied');
    await pump(tester);
    await tester.tap(find.byKey(const Key('storage-delete-speech-tiny')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('storage-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Could not delete the file'), findsOneWidget);
    expect(find.textContaining('secret'), findsNothing);
    expect(find.textContaining('/data'), findsNothing);
    await tester.tap(find.byKey(const Key('error-dialog-ok')));
    await tester.pumpAndSettle();
    await unmount(tester);
  });

  testWidgets('a failed scan shows a card with Try again', (tester) async {
    var fail = true;
    await pump(
      tester,
      report: () async {
        if (fail) throw Exception('/private/path');
        return service.report;
      },
    );
    expect(find.text('Could not read the storage sizes'), findsOneWidget);
    expect(find.textContaining('/private'), findsNothing);
    fail = false;
    await tester.tap(find.byKey(const Key('storage-retry')));
    await tester.pumpAndSettle();
    expect(find.text('Speech model'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('200% text does not overflow', (tester) async {
    await pump(tester, textScale: 2);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });
}
