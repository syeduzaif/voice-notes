import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/material.dart' show ThemeMode;
import 'package:whisper_ggml/whisper_ggml.dart';

import '../../../core/db/app_database.dart';
import '../../summarization/summarizer.dart';
import '../../transcription/spike_language.dart';

/// Keys in the `AppSettings` table.
abstract final class SettingKey {
  static const themeMode = 'themeMode';
  static const summaryModel = 'summaryModel';
  static const language = 'language';
  static const whisperModel = 'whisperModel';

  /// Set to 'true' once the first-run flow has been completed or skipped.
  /// Deliberately not part of [AppPreferences] and never exported in a backup.
  static const firstRunDone = 'firstRunDone';
}

/// Every device preference with its value; unknown stored values were already
/// replaced by the default.
@immutable
class AppPreferences {
  const AppPreferences({
    this.themeMode = ThemeMode.system,
    // D-011: the 1.5B is far more faithful than the 0.5B on this hardware.
    this.summaryModel = SummaryModel.qwen15,
    this.language = SpikeLanguage.auto,
    this.whisperModel = WhisperModel.tiny,
  });

  static const defaults = AppPreferences();

  final ThemeMode themeMode;
  final SummaryModel summaryModel;
  final SpikeLanguage language;
  final WhisperModel whisperModel;

  AppPreferences copyWith({
    ThemeMode? themeMode,
    SummaryModel? summaryModel,
    SpikeLanguage? language,
    WhisperModel? whisperModel,
  }) => AppPreferences(
    themeMode: themeMode ?? this.themeMode,
    summaryModel: summaryModel ?? this.summaryModel,
    language: language ?? this.language,
    whisperModel: whisperModel ?? this.whisperModel,
  );

  @override
  bool operator ==(Object other) =>
      other is AppPreferences &&
      other.themeMode == themeMode &&
      other.summaryModel == summaryModel &&
      other.language == language &&
      other.whisperModel == whisperModel;

  @override
  int get hashCode =>
      Object.hash(themeMode, summaryModel, language, whisperModel);
}

/// Reads and writes device preferences in the local database. Values are
/// stored as the enum name; anything unreadable falls back to the default.
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  Future<AppPreferences> load() async =>
      _parse(await _db.select(_db.appSettings).get());

  Stream<AppPreferences> watch() =>
      _db.select(_db.appSettings).watch().map(_parse);

  Future<void> setThemeMode(ThemeMode v) => _set(SettingKey.themeMode, v.name);

  Future<void> setSummaryModel(SummaryModel v) =>
      _set(SettingKey.summaryModel, v.name);

  Future<void> setLanguage(SpikeLanguage v) =>
      _set(SettingKey.language, v.name);

  Future<void> setWhisperModel(WhisperModel v) =>
      _set(SettingKey.whisperModel, v.name);

  Future<bool> firstRunDone() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals(SettingKey.firstRunDone))).getSingleOrNull();
    return row?.value == 'true';
  }

  Future<void> setFirstRunDone() => _set(SettingKey.firstRunDone, 'true');

  Future<void> _set(String key, String value) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: key, value: value),
      );

  static AppPreferences _parse(List<AppSetting> rows) {
    final raw = {for (final r in rows) r.key: r.value};
    const d = AppPreferences.defaults;
    return AppPreferences(
      themeMode: _enum(
        ThemeMode.values,
        raw[SettingKey.themeMode],
        d.themeMode,
      ),
      summaryModel: _enum(
        SummaryModel.values,
        raw[SettingKey.summaryModel],
        d.summaryModel,
      ),
      language: _enum(
        SpikeLanguage.values,
        raw[SettingKey.language],
        d.language,
      ),
      whisperModel: _enum(
        WhisperModel.values,
        raw[SettingKey.whisperModel],
        d.whisperModel,
      ),
    );
  }

  static T _enum<T extends Enum>(List<T> values, String? raw, T fallback) =>
      values.asNameMap()[raw] ?? fallback;
}
