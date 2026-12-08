import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/app.dart';
import 'package:voice_notes_local/core/app_info.dart';
import 'package:voice_notes_local/core/open_link.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/core/theme/app_theme.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/settings/data/settings_repository.dart';
import 'package:voice_notes_local/features/settings/settings_providers.dart';
import 'package:voice_notes_local/features/settings/ui/settings_page.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';
import 'package:voice_notes_local/features/transcription/spike_language.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.inMemory());
  tearDown(() => db.close());

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }

  /// The settings screen inside an app that follows the stored theme mode.
  Future<ProviderContainer> pump(
    WidgetTester tester, {
    double textScale = 1,
  }) async {
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ref.watch(settingsProvider.select((s) => s.themeMode)),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: const SettingsPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('shows every group with the defaults', (tester) async {
    await pump(tester);
    for (final heading in ['Appearance', 'Summaries', 'Language']) {
      expect(find.text(heading), findsOneWidget);
    }
    expect(find.text('Better (1.5B, 1066 MB)'), findsOneWidget);
    expect(find.text('Auto'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Transcription benchmarks'), 200);
    expect(find.text('Save backup to file'), findsOneWidget);
    expect(find.text('Share backup'), findsOneWidget);
    expect(find.text('Import backup'), findsOneWidget);
    expect(find.text('Transcription benchmarks'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Open source licenses'), 200);
    expect(find.text(kAppVersion), findsOneWidget);
    expect(
      find.text('Everything stays on this device. Nothing is collected.'),
      findsOneWidget,
    );
    expect(find.text('[PUBLIC URL]'), findsNothing);
    await unmount(tester);
  });

  test(
    'the privacy policy address is the https page on the portfolio site',
    () {
      final uri = Uri.parse(kPrivacyPolicyUrl);
      expect(uri.scheme, 'https');
      expect(uri.host, 'syeduzaif.github.io');
      expect(uri.path, '/voice-notes/privacy/');
    },
  );

  group('privacy policy link', () {
    const channel = MethodChannel('voice_notes/links');
    final opened = <Object?>[];
    String? copied;
    var browserOpens = true;

    setUp(() {
      opened.clear();
      copied = null;
      browserOpens = true;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        opened.add(call.arguments);
        return browserOpens;
      });
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
    });
    tearDown(() {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    Future<void> tapPolicy(WidgetTester tester) async {
      await pump(tester);
      await tester.scrollUntilVisible(
        find.byKey(const Key('setting-privacy-policy')),
        200,
      );
      await tester.ensureVisible(
        find.byKey(const Key('setting-privacy-policy')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('setting-privacy-policy')));
      await tester.pumpAndSettle();
    }

    testWidgets('tapping the row opens the address in the browser', (
      tester,
    ) async {
      await tapPolicy(tester);
      expect(opened, [kPrivacyPolicyUrl]);
      expect(copied, isNull);
      await unmount(tester);
    });

    testWidgets('when no browser can open it, the address is copied', (
      tester,
    ) async {
      browserOpens = false;
      await tapPolicy(tester);
      expect(copied, kPrivacyPolicyUrl);
      expect(
        find.text("Couldn't open a browser. The address was copied."),
        findsOneWidget,
      );
      await unmount(tester);
    });

    test('only https addresses are ever sent to the browser', () async {
      expect(await openLink('http://example.com'), isFalse);
      expect(await openLink('file:///etc/hosts'), isFalse);
      expect(await openLink('javascript:alert(1)'), isFalse);
      expect(await openLink('intent://x#Intent;end'), isFalse);
      expect(opened, isEmpty);
      expect(await openLink('https://example.com/'), isTrue);
      expect(opened, ['https://example.com/']);
    });
  });

  testWidgets('shows the privacy policy address, no placeholder', (
    tester,
  ) async {
    await pump(tester);
    await tester.dragUntilVisible(
      find.text('Open source licenses'),
      find.byType(Scrollable).first,
      const Offset(0, -200),
    );
    expect(find.textContaining('PUBLIC URL'), findsNothing);
    // With no address set the row is hidden; once one is set it must show.
    expect(
      find.text('Privacy policy'),
      kPrivacyPolicyUrl.isEmpty ? findsNothing : findsOneWidget,
    );
    if (kPrivacyPolicyUrl.isNotEmpty) {
      expect(find.text(kPrivacyPolicyUrl), findsOneWidget);
    }
    await unmount(tester);
  });

  testWidgets('choosing Dark switches the theme mode at once and saves it', (
    tester,
  ) async {
    final c = await pump(tester);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.system,
    );
    await tester.tap(find.text('Dark'));
    await tester.pump();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    await tester.pumpAndSettle();
    expect(
      (await tester.runAsync(() => SettingsRepository(db).load()))!.themeMode,
      ThemeMode.dark,
    );
    expect(c.read(settingsProvider).themeMode, ThemeMode.dark);
    await unmount(tester);
  });

  testWidgets('shows the stored choice, and a corrupt value as the default', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await SettingsRepository(db).setSummaryModel(SummaryModel.qwen05);
      await db
          .into(db.appSettings)
          .insert(
            AppSettingsCompanion.insert(
              key: SettingKey.themeMode,
              value: 'garbage',
            ),
          );
    });
    final c = await pump(tester);
    await tester.runAsync(() => c.read(settingsProvider.notifier).loaded);
    await tester.pumpAndSettle();
    expect(find.text('Quick (0.5B, 469 MB)'), findsOneWidget);
    final theme = tester.widget<SegmentedButton<ThemeMode>>(
      find.byType(SegmentedButton<ThemeMode>),
    );
    expect(theme.selected, {ThemeMode.system});
    await unmount(tester);
  });

  testWidgets('summary quality can be switched to Quick', (tester) async {
    final c = await pump(tester);
    await tester.tap(find.text('Quick'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).summaryModel, SummaryModel.qwen05);
    expect(find.text('Quick (0.5B, 469 MB)'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('language offers Auto and English only', (tester) async {
    final c = await pump(tester);
    await tester.tap(find.byKey(const Key('setting-language')));
    await tester.pumpAndSettle();
    expect(find.text('Auto'), findsWidgets);
    expect(find.text('English'), findsOneWidget);
    expect(find.textContaining('Urdu'), findsNothing);
    expect(find.byKey(const Key('language-urdu')), findsNothing);
    await tester.tap(find.byKey(const Key('language-english')));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).language, SpikeLanguage.english);
    expect(find.text('English'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('speech model can be chosen from a sheet', (tester) async {
    final c = await pump(tester);
    await tester.tap(find.byKey(const Key('setting-whisper-model')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('whisper-base')));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).whisperModel.modelName, 'base');
    await unmount(tester);
  });

  testWidgets('Benchmarks opens the benchmarks screen', (tester) async {
    await pump(tester);
    await tester.scrollUntilVisible(
      find.byKey(const Key('setting-benchmarks')),
      200,
    );
    await tester.tap(find.byKey(const Key('setting-benchmarks')));
    await tester.pumpAndSettle();
    expect(find.text('No runs yet. Record a note first.'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Save backup asks for a passphrase', (tester) async {
    await pump(tester);
    await tester.scrollUntilVisible(find.text('Save backup to file'), 200);
    // The new Storage row moved the list; bring the row fully into view.
    await tester.ensureVisible(find.text('Save backup to file'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save backup to file'));
    await tester.pumpAndSettle();
    expect(find.text('Repeat passphrase'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await unmount(tester);
  });

  testWidgets(
    'Storage row is listed (the screen itself is tested in storage_page_test)',
    (tester) async {
      await pump(tester);
      await tester.scrollUntilVisible(
        find.byKey(const Key('setting-storage')),
        200,
      );
      expect(find.text('Storage and models'), findsOneWidget);
      await unmount(tester);
    },
  );

  testWidgets('licenses open the license page', (tester) async {
    await pump(tester);
    await tester.scrollUntilVisible(find.text('Open source licenses'), 200);
    await tester.tap(find.text('Open source licenses'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('says nothing about accounts, sign-in, analytics or cloud', (
    tester,
  ) async {
    await pump(tester);
    final text = StringBuffer();
    // Collect text while scrolling through the whole list.
    final list = find.byType(ListView);
    for (var i = 0; i < 6; i++) {
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        text.writeln(t.data ?? t.textSpan?.toPlainText());
      }
      await tester.drag(list, const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    final all = text.toString().toLowerCase();
    expect(all, contains('everything stays on this device'));
    for (final word in [
      'account',
      'sign-in',
      'sign in',
      'analytics',
      'cloud',
    ]) {
      expect(all, isNot(contains(word)), reason: word);
    }
    await unmount(tester);
  });

  testWidgets('segmented choices are at least 48 high', (tester) async {
    await pump(tester);
    for (final type in [
      find.byType(SegmentedButton<ThemeMode>),
      find.byType(SegmentedButton<SummaryModel>),
    ]) {
      expect(tester.getSize(type).height, greaterThanOrEqualTo(48));
    }
    await unmount(tester);
  });

  testWidgets('at 200% text the choices become radio lists, no overflow', (
    tester,
  ) async {
    final c = await pump(tester, textScale: 2);
    expect(find.byType(SegmentedButton<ThemeMode>), findsNothing);
    expect(find.byType(RadioListTile<ThemeMode>), findsNWidgets(3));
    await tester.tap(find.widgetWithText(RadioListTile<ThemeMode>, 'Dark'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).themeMode, ThemeMode.dark);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('dark theme smoke test', (tester) async {
    await tester.runAsync(
      () => SettingsRepository(db).setThemeMode(ThemeMode.dark),
    );
    final c = await pump(tester);
    await tester.runAsync(() => c.read(settingsProvider.notifier).loaded);
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.dark,
    );
    await unmount(tester);
  });

  testWidgets('the whole app follows the stored theme mode', (tester) async {
    final c = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const VoiceNotesApp()),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.system,
    );
    await c.read(settingsProvider.notifier).setThemeMode(ThemeMode.dark);
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    await unmount(tester);
  });
}
