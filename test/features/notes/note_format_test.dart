import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/db/app_database.dart';
import 'package:voice_notes_local/features/notes/data/notes_repository.dart';
import 'package:voice_notes_local/features/notes/note_format.dart';

String title({String t = '', String s = '', String tr = ''}) =>
    noteTitle(title: t, summary: s, transcript: tr);

void main() {
  group('noteTitle', () {
    test('a larger maxChars keeps more of a long first sentence', () {
      const long =
          'A to-do list for tomorrow: move the dentist appointment, collect '
          'the parcel before noon, send the draft to Sam and book weekend '
          'train tickets.';
      expect(
        noteTitle(title: '', summary: long, transcript: '', maxChars: 200),
        long.substring(0, long.length - 1),
      );
    });

    test('a long sentence is cut at its first clause, without dots', () {
      const long =
          'Tomorrow: Call someone in the morning about the lunch plan, buy '
          'milk and eggs on the way home, be ready for a voice call to the '
          'client by 5 PM.';
      const want = 'Tomorrow: Call someone in the morning about the lunch plan';
      expect(title(s: long), want);
      expect(
        noteTitle(title: '', summary: long, transcript: '', maxChars: 140),
        want,
      );
    });

    test('with no clause break a long sentence is cut at a word', () {
      final long = List.filled(30, 'word').join(' ');
      expect(title(s: long), endsWith('...'));
    });

    test('a title the user set wins', () {
      expect(title(t: ' My idea ', s: 'Other', tr: 'x'), 'My idea');
    });

    test('uses the first line of the summary', () {
      expect(title(s: 'Plan the week\nBook flights'), 'Plan the week');
    });

    test('uses the first sentence of a one-line summary', () {
      expect(
        title(s: 'Call the bank today. Then buy milk and eggs.'),
        'Call the bank today',
      );
    });

    test('skips blank lines and bullet or heading marks', () {
      expect(title(s: '\n  ## - Weekend trip'), 'Weekend trip');
    });

    test('falls back to the transcript, then to Untitled note', () {
      expect(title(tr: 'um so tomorrow I need to'), 'um so tomorrow I need to');
      expect(title(), untitledNote);
      expect(title(s: '  \n ', tr: ''), untitledNote);
    });

    test('long text is cut at a word with an ellipsis', () {
      final t = title(tr: List.filled(30, 'word').join(' '));
      expect(t.length, lessThanOrEqualTo(63));
      expect(t, endsWith('...'));
      expect(t, isNot(contains('wor...')));
    });

    test('works for Urdu text', () {
      expect(title(tr: 'کل مجھے بینک جانا ہے'), 'کل مجھے بینک جانا ہے');
    });
  });

  group('friendlyDate', () {
    final now = DateTime(2026, 12, 5, 16, 0);

    test('today and yesterday with a 12-hour time', () {
      expect(
        friendlyDate(DateTime(2026, 12, 5, 15, 18), now: now),
        'Today 3:18 PM',
      );
      expect(
        friendlyDate(DateTime(2026, 12, 4, 0, 5), now: now),
        'Yesterday 12:05 AM',
      );
      expect(
        friendlyDate(DateTime(2026, 12, 5, 12, 0), now: now),
        'Today 12:00 PM',
      );
    });

    test('yesterday is by calendar day, not 24 hours', () {
      expect(
        friendlyDate(
          DateTime(2026, 12, 4, 23, 59),
          now: DateTime(2026, 12, 5, 0, 1),
        ),
        'Yesterday 11:59 PM',
      );
    });

    test('older notes get a short date, with the year if not this year', () {
      expect(friendlyDate(DateTime(2026, 11, 12, 9), now: now), '12 Nov');
      expect(friendlyDate(DateTime(2025, 11, 12, 9), now: now), '12 Nov 2025');
    });
  });

  group('with the database', () {
    late AppDatabase db;
    late NotesRepository repo;
    setUp(() {
      db = AppDatabase.inMemory();
      repo = NotesRepository(db);
    });
    tearDown(() => db.close());

    String shown(Note n) =>
        noteTitle(title: n.title, summary: n.summary, transcript: n.transcript);

    test(
      'the derived title is not stored, so a user title can come later',
      () async {
        final id = await repo.create();
        await repo.saveSummary(id, 'Plan the week.', const []);
        final n = (await repo.watchAll().first).single;
        expect(n.title, '');
        expect(shown(n), 'Plan the week');
      },
    );

    test('a deleted note keeps no text to derive a title from', () async {
      final id = await repo.create();
      await repo.updateTranscript(id, 'secret words');
      await repo.deleteNote(id);
      final row = await (db.select(db.notes)).getSingle();
      expect(row.deletedAt, isNotNull);
      expect(shown(row), untitledNote);
    });
  });
}
