import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/settings/data/settings_repository.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';
import 'package:voice_notes_local/features/transcription/spike_language.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository repo;

  setUp(() {
    db = AppDatabase.inMemory();
    repo = SettingsRepository(db);
  });
  tearDown(() => db.close());

  Future<void> putRaw(String key, String value) => db
      .into(db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: key, value: value),
      );

  test('an empty table gives the defaults (D-010, D-011)', () async {
    final prefs = await repo.load();
    expect(prefs, AppPreferences.defaults);
    expect(prefs.themeMode, ThemeMode.system);
    expect(prefs.summaryModel, SummaryModel.qwen15);
    expect(prefs.language, SpikeLanguage.auto);
    expect(prefs.whisperModel, WhisperModel.tiny);
  });

  test('every key round-trips', () async {
    await repo.setThemeMode(ThemeMode.dark);
    await repo.setSummaryModel(SummaryModel.qwen05);
    await repo.setLanguage(SpikeLanguage.english);
    await repo.setWhisperModel(WhisperModel.small);
    final prefs = await repo.load();
    expect(prefs.themeMode, ThemeMode.dark);
    expect(prefs.summaryModel, SummaryModel.qwen05);
    expect(prefs.language, SpikeLanguage.english);
    expect(prefs.whisperModel, WhisperModel.small);
  });

  test('setting a key twice keeps one row', () async {
    await repo.setThemeMode(ThemeMode.dark);
    await repo.setThemeMode(ThemeMode.light);
    expect(await db.select(db.appSettings).get(), hasLength(1));
    expect((await repo.load()).themeMode, ThemeMode.light);
  });

  test(
    'an unknown or corrupt stored value falls back to the default',
    () async {
      await putRaw(SettingKey.themeMode, 'purple');
      await putRaw(SettingKey.summaryModel, '');
      await putRaw(SettingKey.language, 'klingon');
      await putRaw(SettingKey.whisperModel, '{{not a model');
      expect(await repo.load(), AppPreferences.defaults);
    },
  );

  test(
    'a stored Urdu choice from an older version reads back as Auto',
    () async {
      await putRaw(SettingKey.language, 'urdu');
      await repo.setThemeMode(ThemeMode.dark);
      final prefs = await repo.load();
      expect(prefs.language, SpikeLanguage.auto);
      expect(prefs.themeMode, ThemeMode.dark);
    },
  );

  test('one corrupt value does not reset the others', () async {
    await repo.setLanguage(SpikeLanguage.english);
    await putRaw(SettingKey.themeMode, 'purple');
    final prefs = await repo.load();
    expect(prefs.themeMode, ThemeMode.system);
    expect(prefs.language, SpikeLanguage.english);
  });

  test('the first-run flag is not a preference', () async {
    await putRaw('firstRunDone', 'true');
    expect(await repo.load(), AppPreferences.defaults);
  });

  test(
    'first-run flag: absent, set, and only the exact value counts',
    () async {
      expect(await repo.firstRunDone(), isFalse);
      await putRaw('firstRunDone', 'maybe');
      expect(await repo.firstRunDone(), isFalse);
      await repo.setFirstRunDone();
      expect(await repo.firstRunDone(), isTrue);
      await repo.setFirstRunDone(); // idempotent
      expect(await repo.firstRunDone(), isTrue);
    },
  );

  test('unrelated keys are ignored', () async {
    await putRaw('somethingElse', 'x');
    expect(await repo.load(), AppPreferences.defaults);
  });

  test('watch emits when a value changes', () async {
    final seen = <ThemeMode>[];
    final sub = repo.watch().listen((p) => seen.add(p.themeMode));
    await pumpEventQueue();
    await repo.setThemeMode(ThemeMode.dark);
    await pumpEventQueue();
    await sub.cancel();
    expect(seen.first, ThemeMode.system);
    expect(seen.last, ThemeMode.dark);
  });

  test('copyWith changes only the given field', () {
    final next = AppPreferences.defaults.copyWith(
      language: SpikeLanguage.english,
    );
    expect(next.language, SpikeLanguage.english);
    expect(next.themeMode, ThemeMode.system);
    expect(next, isNot(AppPreferences.defaults));
    expect(next.hashCode, isNot(AppPreferences.defaults.hashCode));
  });
}
