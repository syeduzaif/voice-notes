import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/backup/backup_crypto.dart';
import 'package:voice_notes_local/features/backup/backup_service.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';
import 'package:voice_notes_local/features/notes/task_list.dart';
import 'package:voice_notes_local/features/settings/data/settings_repository.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';
import 'package:voice_notes_local/features/transcription/spike_language.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

const _fast = KdfParams(memoryKb: 64, iterations: 1);

void main() {
  group('settings and backups', settingsAndBackupTests);

  late AppDatabase a;
  late AppDatabase b;
  late NotesRepository repoA;
  late NotesRepository repoB;
  var tick = 0;
  DateTime clock() => DateTime.utc(2026, 1, 1).add(Duration(minutes: tick++));

  setUp(() {
    tick = 0;
    a = AppDatabase.inMemory();
    b = AppDatabase.inMemory();
    repoA = NotesRepository(a, clock: clock);
    repoB = NotesRepository(b, clock: clock);
  });
  tearDown(() async {
    await a.close();
    await b.close();
  });

  test('export then import copies notes to another phone', () async {
    final id = await repoA.create(title: 'Groceries');
    await repoA.updateTranscript(id, 'buy milk');
    await repoA.saveSummary(id, 'Buy milk.', ['Buy milk']);

    final file = await BackupService(a).export('pw-12345', params: _fast);
    final summary = await BackupService(b).import(file, 'pw-12345');

    expect(summary.added, 1);
    final copied = (await b.select(b.notes).get()).single;
    expect(copied.title, 'Groceries');
    expect(copied.transcript, 'buy milk');
    expect(copied.summary, 'Buy milk.');
    expect(copied.tasks, 'Buy milk');
    expect(copied.audioPath, isNull);
  });

  test('a backup round trip keeps ticked tasks and a custom title', () async {
    final id = await repoA.create();
    await repoA.updateTranscript(id, 'buy milk and call sam');
    await repoA.saveSummary(id, 'Errands.', ['Buy milk', 'Call Sam']);
    final tasks = (await a.select(a.notes).getSingle()).tasks;
    await repoA.setTaskDone(id, 1, true, expected: tasks);
    await repoA.renameNote(id, 'My errands');

    final file = await BackupService(a).export('pw-12345', params: _fast);
    await BackupService(b).import(file, 'pw-12345');

    final copied = (await b.select(b.notes).get()).single;
    expect(copied.title, 'My errands');
    expect(copied.tasks, 'Buy milk\n[x] Call Sam');
  });

  test('an old backup with plain task lines imports as all open', () async {
    final id = await repoA.create();
    await repoA.updateTranscript(id, 'buy milk');
    await repoA.saveSummary(id, 'Buy milk.', ['Buy milk', 'Call Sam']);

    final file = await BackupService(a).export('pw-12345', params: _fast);
    await BackupService(b).import(file, 'pw-12345');

    final copied = (await b.select(b.notes).get()).single;
    expect(parseTasks(copied.tasks).map((t) => t.done), [false, false]);
  });

  test('importing the same file twice is idempotent', () async {
    await repoA.create(title: 'one');
    final file = await BackupService(a).export('pw-12345', params: _fast);
    final svc = BackupService(b);

    await svc.import(file, 'pw-12345');
    final second = await svc.import(file, 'pw-12345');

    expect(second.added, 0);
    expect(second.updated, 0);
    expect(second.unchanged, 1);
    expect(await b.select(b.notes).get(), hasLength(1));
  });

  test('an update keeps the local audio file attached', () async {
    final idA = await repoA.create(title: 'v1');
    final file1 = await BackupService(a).export('pw-12345', params: _fast);
    await BackupService(b).import(file1, 'pw-12345');
    // Phone B attaches audio to its copy.
    await (b.update(b.notes))
        .write(const NotesCompanion(audioPath: Value('/audio/b.wav')));

    // Phone A edits the note later and exports again.
    await repoA.updateTranscript(idA, 'edited on A');
    final file2 = await BackupService(a).export('pw-12345', params: _fast);
    final summary = await BackupService(b).import(file2, 'pw-12345');

    expect(summary.updated, 1);
    final note = (await b.select(b.notes).get()).single;
    expect(note.transcript, 'edited on A');
    expect(note.audioPath, '/audio/b.wav');
  });

  test('this phone keeps its newer edit over an older backup', () async {
    final idA = await repoA.create(title: 'shared');
    final old = await BackupService(a).export('pw-12345', params: _fast);
    await BackupService(b).import(old, 'pw-12345');

    // B edits after the backup was made.
    await (b.update(b.notes)).write(
      NotesCompanion(
        transcript: const Value('newer on B'),
        updatedAt: Value(DateTime.utc(2030)),
      ),
    );
    expect(idA, isNotNull);

    final summary = await BackupService(b).import(old, 'pw-12345');
    expect(summary.keptLocal, 1);
    expect((await b.select(b.notes).get()).single.transcript, 'newer on B');
  });

  test('deleted notes stay deleted after restore', () async {
    final id = await repoA.create(title: 'gone');
    await repoA.deleteNote(id);
    final file = await BackupService(a).export('pw-12345', params: _fast);

    await BackupService(b).import(file, 'pw-12345');

    expect(await repoB.watchAll().first, isEmpty);
    expect(await b.select(b.notes).get(), hasLength(1));
  });

  test(
    'a backup made after deleting holds no text of the deleted note',
    () async {
      final id = await repoA.create(title: 'Private title');
      await repoA.updateTranscript(id, 'private transcript words');
      await repoA.saveSummary(id, 'private summary', ['private task']);
      await repoA.deleteNote(id);

      final notes = await BackupService(a).snapshot();

      expect(notes, hasLength(1));
      final n = notes.single;
      expect(n.isDeleted, isTrue);
      expect([n.title, n.transcript, n.summary, n.tasks], everyElement(''));
    },
  );

  test('deleting after a backup removes the note on the other phone', () async {
    final id = await repoA.create(title: 'shared');
    await repoA.updateTranscript(id, 'remember the invoice');
    final first = await BackupService(a).export('pw-12345', params: _fast);
    await BackupService(b).import(first, 'pw-12345');
    expect(await repoB.watchAll().first, hasLength(1));

    await repoA.deleteNote(id);
    final second = await BackupService(a).export('pw-12345', params: _fast);
    final summary = await BackupService(b).import(second, 'pw-12345');

    expect(summary.updated, 1);
    expect(await repoB.watchAll().first, isEmpty);
    expect((await b.select(b.notes).get()).single.transcript, '');
  });

  test('imported notes are searchable', () async {
    final id = await repoA.create();
    await repoA.updateTranscript(id, 'dentist next week');
    final file = await BackupService(a).export('pw-12345', params: _fast);

    await BackupService(b).import(file, 'pw-12345');

    expect(await repoB.search('dentist').first, hasLength(1));
  });

  test('wrong passphrase leaves the database untouched', () async {
    await repoA.create(title: 'secret');
    final file = await BackupService(a).export('right-pass', params: _fast);

    await expectLater(
      BackupService(b).import(file, 'wrong-pass'),
      throwsA(isA<BackupCryptoException>()),
    );
    expect(await b.select(b.notes).get(), isEmpty);
  });

  test('a transcript edited on one phone wins on the other', () async {
    final id = await repoA.create(title: 'Talk');
    await repoA.updateTranscript(id, 'buy mlik');
    final first = await BackupService(a).export('pw-12345', params: _fast);
    await BackupService(b).import(first, 'pw-12345');

    await repoA.editTranscript(id, 'buy milk');
    final second = await BackupService(a).export('pw-12345', params: _fast);
    final summary = await BackupService(b).import(second, 'pw-12345');

    expect(summary.updated, 1);
    expect((await b.select(b.notes).get()).single.transcript, 'buy milk');
  });
}

void settingsAndBackupTests() {
  late AppDatabase a;
  late AppDatabase b;

  setUp(() {
    a = AppDatabase.inMemory();
    b = AppDatabase.inMemory();
  });
  tearDown(() async {
    await a.close();
    await b.close();
  });

  test('a backup does not contain any setting key or value', () async {
    await NotesRepository(a).create(title: 'Groceries');
    final settings = SettingsRepository(a);
    await settings.setThemeMode(ThemeMode.dark);
    await settings.setSummaryModel(SummaryModel.qwen05);
    await settings.setLanguage(SpikeLanguage.english);
    await settings.setWhisperModel(WhisperModel.small);
    await settings.setFirstRunDone();

    final file = await BackupService(a).export('pw-12345', params: _fast);
    final plain = utf8.decode(await decryptBackup(file, 'pw-12345'));

    expect(plain, contains('Groceries'));
    for (final secret in [
      SettingKey.themeMode,
      SettingKey.summaryModel,
      SettingKey.language,
      SettingKey.whisperModel,
      SettingKey.firstRunDone,
      'dark',
      'qwen05',
      'english',
      'small',
      'app_settings',
    ]) {
      expect(plain, isNot(contains(secret)), reason: secret);
    }
  });

  test('importing a backup leaves this phone settings alone', () async {
    final id = await NotesRepository(a).create(title: 'From A');
    await NotesRepository(a).updateTranscript(id, 'older backup text');
    // The file has no settings at all, like every backup made before v4.
    final file = await BackupService(a).export('pw-12345', params: _fast);

    await SettingsRepository(b).setThemeMode(ThemeMode.light);
    await SettingsRepository(b).setLanguage(SpikeLanguage.english);
    final summary = await BackupService(b).import(file, 'pw-12345');

    expect(summary.added, 1);
    final prefs = await SettingsRepository(b).load();
    expect(prefs.themeMode, ThemeMode.light);
    expect(prefs.language, SpikeLanguage.english);
    expect(await b.select(b.appSettings).get(), hasLength(2));
  });
}
