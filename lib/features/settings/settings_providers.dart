import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:whisper_ggml/whisper_ggml.dart';

import '../../core/log.dart';
import '../notes/notes_providers.dart';
import '../summarization/summarizer.dart';
import '../transcription/spike_language.dart';
import 'data/settings_repository.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(databaseProvider)),
);

/// Device preferences. State starts at the defaults and switches to the stored
/// values once they are read ([loaded]); a change updates state first (the UI
/// reacts at once) and is then written to the database.
class SettingsController extends Notifier<AppPreferences> {
  late final Future<void> loaded = _load();
  var _changed = false;

  @override
  AppPreferences build() {
    unawaited(loaded);
    return AppPreferences.defaults;
  }

  Future<void> _load() async {
    try {
      final stored = await ref.read(settingsRepositoryProvider).load();
      // A choice made while loading wins over what was stored.
      if (ref.mounted && !_changed) state = stored;
    } catch (e, st) {
      loge('settings', 'could not read settings, using defaults', e, st);
    }
  }

  Future<void> _write(
    AppPreferences next,
    Future<void> Function(SettingsRepository) save,
  ) async {
    _changed = true;
    state = next;
    try {
      await save(ref.read(settingsRepositoryProvider));
    } catch (e, st) {
      loge('settings', 'could not save setting', e, st);
    }
  }

  Future<void> setThemeMode(ThemeMode v) =>
      _write(state.copyWith(themeMode: v), (r) => r.setThemeMode(v));

  Future<void> setSummaryModel(SummaryModel v) =>
      _write(state.copyWith(summaryModel: v), (r) => r.setSummaryModel(v));

  Future<void> setLanguage(SpikeLanguage v) =>
      _write(state.copyWith(language: v), (r) => r.setLanguage(v));

  Future<void> setWhisperModel(WhisperModel v) =>
      _write(state.copyWith(whisperModel: v), (r) => r.setWhisperModel(v));
}

final settingsProvider = NotifierProvider<SettingsController, AppPreferences>(
  SettingsController.new,
);
