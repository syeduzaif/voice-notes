import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';

void main() {
  late AppDatabase db;
  late NotesRepository repo;

  setUp(() {
    db = AppDatabase.inMemory();
    repo = NotesRepository(db);
  });
  tearDown(() => db.close());

  Future<int> note(String transcript, {String summary = ''}) async {
    final id = await repo.create();
    await repo.updateTranscript(id, transcript);
    if (summary.isNotEmpty) await repo.saveSummary(id, summary, const []);
    return id;
  }

  test('finds notes by a word in the transcript', () async {
    await note('buy milk and eggs tomorrow');
    await note('book the dentist next week');
    final hits = await repo.search('dentist').first;
    expect(hits, hasLength(1));
    expect(hits.single.transcript, contains('dentist'));
  });

  test('matches prefixes and ignores case', () async {
    await note('Call Sam about the lunch plan');
    expect(await repo.search('lun').first, hasLength(1));
    expect(await repo.search('SAM').first, hasLength(1));
  });

  test('searches summaries and tasks too', () async {
    final id = await note('uh so', summary: 'Invoice due Friday');
    await repo.saveSummary(id, 'Invoice due Friday', ['Pay the plumber']);
    expect(await repo.search('invoice').first, hasLength(1));
    expect(await repo.search('plumber').first, hasLength(1));
  });

  test('requires every word to match', () async {
    await note('milk and eggs');
    await note('milk only');
    expect(await repo.search('milk eggs').first, hasLength(1));
  });

  test('soft-deleted notes are not found', () async {
    final id = await note('secret dentist plan');
    await repo.deleteNote(id);
    expect(await repo.search('dentist').first, isEmpty);
  });

  test('edits are reflected in search results', () async {
    final id = await note('first version about apples');
    expect(await repo.search('oranges').first, isEmpty);
    await repo.updateTranscript(id, 'now about oranges');
    expect(await repo.search('oranges').first, hasLength(1));
    expect(await repo.search('apples').first, isEmpty);
  });

  test('finds Urdu script', () async {
    await note('کل دودھ خریدنا ہے');
    expect(await repo.search('دودھ').first, hasLength(1));
  });

  test('punctuation and quotes in the query do not break the search', () async {
    await note('plain note');
    for (final q in ['"', "it's", 'a"b', '(', 'x*', 'AND', 'NEAR(']) {
      await expectLater(repo.search(q).first, completes, reason: q);
    }
  });

  test('empty query lists everything', () async {
    await note('one');
    await note('two');
    expect(await repo.search('   ').first, hasLength(2));
  });

  test('new notes get a unique sync id', () async {
    await repo.create();
    await repo.create();
    final ids = (await db.select(db.notes).get()).map((n) => n.syncId).toList();
    expect(ids.every((i) => i != null && i.length == 36), isTrue);
    expect(ids.toSet(), hasLength(2));
  });

  test(
    'finds a ticked task by its words and a note by its custom title',
    () async {
      final id = await note('uh so', summary: 'Errands');
      await repo.saveSummary(id, 'Errands', ['Pay the plumber', 'Buy stamps']);
      final tasks = (await db.select(db.notes).getSingle()).tasks;
      await repo.setTaskDone(id, 0, true, expected: tasks);

      expect(await repo.search('plumber').first, hasLength(1));
      expect(await repo.search('stamps').first, hasLength(1));

      await repo.renameNote(id, 'Quarterly chores');
      expect(await repo.search('chores').first, hasLength(1));
      await repo.renameNote(id, '');
      expect(await repo.search('chores').first, isEmpty);
    },
  );
}
