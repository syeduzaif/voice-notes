// QA pass 1: transcript editing with empty, huge and right-to-left text.
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';
import 'package:voice_notes_local/features/notes/transcript_edit.dart';

void main() {
  late AppDatabase db;
  late NotesRepository repo;
  setUp(() {
    db = AppDatabase.inMemory();
    repo = NotesRepository(db);
  });
  tearDown(() => db.close());

  Future<String> stored(int id) async => (await (db.select(
    db.notes,
  )..where((t) => t.id.equals(id))).getSingle()).transcript;

  test('whitespace-only edit is rejected and the old text stays', () async {
    final id = await repo.create();
    await repo.updateTranscript(id, 'hello world');
    expect(await repo.editTranscript(id, '  \n\t '), isFalse);
    expect(await stored(id), 'hello world');
  });

  test('exactly the limit is saved, one more is not', () async {
    final id = await repo.create();
    await repo.updateTranscript(id, 'seed');
    expect(await repo.editTranscript(id, 'a' * kMaxTranscriptChars), isTrue);
    expect(
      await repo.editTranscript(id, 'b' * (kMaxTranscriptChars + 1)),
      isFalse,
    );
    expect((await stored(id)).length, kMaxTranscriptChars);
  });

  test('Urdu text round-trips unchanged and is searchable', () async {
    final id = await repo.create();
    await repo.updateTranscript(id, 'seed');
    const urdu = 'کل صبح دودھ خریدنا ہے\nاور علی کو فون کرنا ہے';
    expect(await repo.editTranscript(id, '$urdu\r\n'), isTrue);
    expect(await stored(id), urdu);
    final hits = await db
        .customSelect(
          "SELECT rowid FROM notes_fts WHERE notes_fts MATCH 'دودھ'",
        )
        .get();
    expect(hits, hasLength(1));
  });

  test('mixed Urdu and English normalizes only line endings and edges', () {
    expect(normalizeTranscript(' meeting کل ہے \r\nok '), 'meeting کل ہے \nok');
  });

  test('a stale edit (expected differs) does not overwrite', () async {
    final id = await repo.create();
    await repo.updateTranscript(id, 'one');
    expect(await repo.editTranscript(id, 'two', expected: 'other'), isFalse);
    expect(await stored(id), 'one');
  });

  test('editing a deleted note is refused and keeps it erased', () async {
    final id = await repo.create();
    await repo.updateTranscript(id, 'secret');
    await repo.deleteNote(id);
    expect(await repo.editTranscript(id, 'back again'), isFalse);
    expect(await stored(id), '');
  });

  test('a no-op edit does not move updatedAt', () async {
    final id = await repo.create();
    await repo.updateTranscript(id, 'same');
    final before = (await (db.select(
      db.notes,
    )..where((t) => t.id.equals(id))).getSingle()).updatedAt;
    expect(await repo.editTranscript(id, ' same \r\n'), isFalse);
    final after = (await (db.select(
      db.notes,
    )..where((t) => t.id.equals(id))).getSingle()).updatedAt;
    expect(after, before);
  });
}
