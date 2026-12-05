import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/notes_providers.dart';
import 'package:voice_notes_local/features/settings/data/settings_repository.dart';
import 'package:voice_notes_local/features/settings/settings_providers.dart';
import 'package:voice_notes_local/features/summarization/summarization_controller.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';
import 'package:voice_notes_local/features/transcription/transcription_controller.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.inMemory());
  tearDown(() => db.close());

  /// A container on [db] with a live listener (autoDispose-safe, and the
  /// settings provider keeps loading while it is listened to).
  ProviderContainer open() {
    final c = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(c.dispose);
    c.listen(settingsProvider, (_, _) {});
    return c;
  }

  test('starts at the defaults', () async {
    final c = open();
    await c.read(settingsProvider.notifier).loaded;
    expect(c.read(settingsProvider), AppPreferences.defaults);
  });

  test('a change applies at once and is written to the database', () async {
    final c = open();
    final write = c
        .read(settingsProvider.notifier)
        .setThemeMode(ThemeMode.dark);
    expect(c.read(settingsProvider).themeMode, ThemeMode.dark);
    await write;
    expect((await SettingsRepository(db).load()).themeMode, ThemeMode.dark);
  });

  test(
    'choices survive rebuilding the container on the same database',
    () async {
      final first = open();
      final n = first.read(settingsProvider.notifier);
      await n.loaded;
      await n.setThemeMode(ThemeMode.dark);
      await n.setSummaryModel(SummaryModel.qwen05);
      await n.setLanguage(SpikeLanguage.english);
      await n.setWhisperModel(WhisperModel.base);
      first.dispose();

      final second = open();
      await second.read(settingsProvider.notifier).loaded;
      final prefs = second.read(settingsProvider);
      expect(prefs.themeMode, ThemeMode.dark);
      expect(prefs.summaryModel, SummaryModel.qwen05);
      expect(prefs.language, SpikeLanguage.english);
      expect(prefs.whisperModel, WhisperModel.base);
    },
  );

  test('a choice made while loading is not overwritten by the load', () async {
    await SettingsRepository(db).setThemeMode(ThemeMode.light);
    final c = open();
    final n = c.read(settingsProvider.notifier);
    final write = n.setThemeMode(ThemeMode.dark);
    await n.loaded;
    await write;
    expect(c.read(settingsProvider).themeMode, ThemeMode.dark);
  });

  test('a choice made while loading keeps the other stored settings', () async {
    final repo = SettingsRepository(db);
    await repo.setLanguage(SpikeLanguage.english);
    await repo.setWhisperModel(WhisperModel.base);
    await repo.setSummaryModel(SummaryModel.qwen05);
    final c = open();
    final n = c.read(settingsProvider.notifier);
    final write = n.setThemeMode(ThemeMode.dark);
    await n.loaded;
    await write;
    final prefs = c.read(settingsProvider);
    expect(prefs.themeMode, ThemeMode.dark);
    expect(prefs.language, SpikeLanguage.english);
    expect(prefs.whisperModel, WhisperModel.base);
    expect(prefs.summaryModel, SummaryModel.qwen05);
    // Later writes must not bring the dropped values back to the defaults.
    await n.setThemeMode(ThemeMode.light);
    final stored = await repo.load();
    expect(stored.language, SpikeLanguage.english);
    expect(stored.whisperModel, WhisperModel.base);
  });

  test('a database that cannot be read leaves the defaults', () async {
    final broken = AppDatabase.inMemory();
    await broken.close();
    final c = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(broken)],
    );
    addTearDown(c.dispose);
    c.listen(settingsProvider, (_, _) {});
    await c.read(settingsProvider.notifier).loaded;
    expect(c.read(settingsProvider), AppPreferences.defaults);
  });

  group('the processing controllers read the stored settings', () {
    test('summary model', () async {
      await SettingsRepository(db).setSummaryModel(SummaryModel.qwen05);
      final c = open();
      expect(c.read(selectedSummaryModelProvider), SummaryModel.qwen15);
      await c.read(settingsProvider.notifier).loaded;
      expect(c.read(selectedSummaryModelProvider), SummaryModel.qwen05);
    });

    test('language reaches the transcriber', () async {
      await SettingsRepository(db).setLanguage(SpikeLanguage.english);
      final c = open();
      c.listen(selectedLanguageProvider, (_, _) {});
      await c.read(settingsProvider.notifier).loaded;
      expect(c.read(selectedLanguageProvider), SpikeLanguage.english);
      expect(c.read(selectedLanguageProvider).code, 'en');
    });

    test('speech model', () async {
      await SettingsRepository(db).setWhisperModel(WhisperModel.small);
      final c = open();
      c.listen(selectedModelProvider, (_, _) {});
      await c.read(settingsProvider.notifier).loaded;
      expect(c.read(selectedModelProvider), WhisperModel.small);
    });

    test('selecting through the old providers persists', () async {
      final c = open();
      c.listen(selectedLanguageProvider, (_, _) {});
      c.read(selectedLanguageProvider.notifier).select(SpikeLanguage.english);
      await c.read(settingsProvider.notifier).loaded;
      await pumpEventQueue();
      expect(
        (await SettingsRepository(db).load()).language,
        SpikeLanguage.english,
      );
    });
  });
}
