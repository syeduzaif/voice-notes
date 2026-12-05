// QA pass 1: a returning user must never see first run, a fresh user must.
// Settings and the first-run flag must never leave the phone in a backup.
import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/backup/backup_crypto.dart';
import 'package:voice_notes_local/features/backup/backup_service.dart';
import 'package:voice_notes_local/features/first_run/first_run_controller.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';
import 'package:voice_notes_local/features/settings/data/settings_repository.dart';
import 'package:voice_notes_local/features/transcription/spike_language.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  setUp(() => db = AppDatabase.inMemory());
  tearDown(() => db.close());

  test('fresh install: first run is pending and nothing is written', () async {
    expect(await firstRunPending(db), isTrue);
    expect(await SettingsRepository(db).firstRunDone(), isFalse);
  });

  test('returning user with only a soft-deleted note never sees it', () async {
    final repo = NotesRepository(db);
    final id = await repo.create();
    await repo.deleteNote(id);
    expect(await firstRunPending(db), isFalse);
    expect(await SettingsRepository(db).firstRunDone(), isTrue);
  });

  test('flag set: stays false even with no notes', () async {
    await SettingsRepository(db).setFirstRunDone();
    expect(await firstRunPending(db), isFalse);
  });

  test('backup export contains no setting and no first-run flag', () async {
    final repo = NotesRepository(db);
    await repo.create(title: 'Groceries');
    final s = SettingsRepository(db);
    await s.setFirstRunDone();
    await s.setLanguage(SpikeLanguage.english);
    const params = KdfParams(memoryKb: 64, iterations: 1);
    final file = await BackupService(db).export('pw', params: params);
    final plain = utf8.decode(await decryptBackup(file, 'pw'));
    expect(plain, isNot(contains('firstRunDone')));
    expect(plain, isNot(contains('themeMode')));
    expect(plain, isNot(contains('summaryModel')));
    expect(plain, contains('Groceries'));
  });

  test('importing a backup does not set or clear the first-run flag', () async {
    final src = AppDatabase.inMemory();
    addTearDown(src.close);
    await NotesRepository(src).create(title: 'x');
    const params = KdfParams(memoryKb: 64, iterations: 1);
    final file = await BackupService(src).export('pw', params: params);
    await BackupService(db).import(file, 'pw');
    expect(await SettingsRepository(db).firstRunDone(), isFalse);
    // Notes exist now, so a later launch counts as a returning user.
    expect(await firstRunPending(db), isFalse);
  });
}
