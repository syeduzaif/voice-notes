import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';

void main() {
  late AppDatabase db;
  late NotesRepository repo;
  var tick = 0;

  setUp(() {
    db = AppDatabase.inMemory();
    tick = 0;
    repo = NotesRepository(
      db,
      clock: () => DateTime(2026, 1, 1).add(Duration(minutes: tick++)),
    );
  });

  tearDown(() => db.close());

  test('creates notes and lists newest first', () async {
    await repo.create(title: 'first');
    await repo.create(title: 'second');
    final notes = await repo.watchAll().first;
    expect(notes.map((n) => n.title), ['second', 'first']);
  });

  test('soft-deleted notes are hidden but kept in the table', () async {
    final id = await repo.create(title: 'gone');
    await repo.softDelete(id);
    expect(await repo.watchAll().first, isEmpty);
    expect(await db.select(db.notes).get(), hasLength(1));
  });

  test('updating the transcript bumps updatedAt', () async {
    final id = await repo.create();
    final before = (await repo.watchAll().first).single.updatedAt;
    await repo.updateTranscript(id, 'hello world');
    final after = (await repo.watchAll().first).single;
    expect(after.transcript, 'hello world');
    expect(after.updatedAt.isAfter(before), isTrue);
  });
}
