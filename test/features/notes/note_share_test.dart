import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/notes/note_share.dart';

void main() {
  final now = DateTime(2026, 12, 5, 16);
  final created = DateTime(2026, 12, 5, 15, 18);

  String text({
    String title = '',
    String summary = 'Plan the week.',
    String tasks = 'Buy milk\nCall Sam',
    String transcript = 'I need to buy milk and call Sam.',
    ShareSections include = const ShareSections(),
  }) => noteShareText(
    title: title,
    summary: summary,
    tasks: tasks,
    transcript: transcript,
    createdAt: created,
    now: now,
    include: include,
  );

  test('full layout: title, date, summary, tasks, transcript', () {
    expect(
      text(),
      'Plan the week\n'
      'Today 3:18 PM\n'
      '\n'
      'Summary\n'
      'Plan the week.\n'
      '\n'
      'Tasks\n'
      '- [ ] Buy milk\n'
      '- [ ] Call Sam\n'
      '\n'
      'Transcript\n'
      'I need to buy milk and call Sam.',
    );
  });

  test('a user title wins over the derived one', () {
    expect(text(title: 'Weekly plan'), startsWith('Weekly plan\nToday'));
  });

  test('unselected sections are left out', () {
    final t = text(include: const ShareSections(transcript: false));
    expect(t, isNot(contains('Transcript')));
    expect(t, contains('Summary'));
    final only = text(
      include: const ShareSections(summary: false, tasks: false),
    );
    expect(only, isNot(contains('Summary')));
    expect(only, isNot(contains('Tasks')));
    expect(only, contains('Transcript\nI need'));
  });

  test('empty sections have no heading', () {
    final t = text(summary: '', tasks: '');
    expect(t, isNot(contains('Summary')));
    expect(t, isNot(contains('Tasks')));
    expect(t, startsWith('I need to buy milk and call Sam\nToday'));
  });

  test('blank task lines are skipped and Urdu text is kept', () {
    final t = text(tasks: 'one\n\n  \ntwo', transcript: 'یہ ایک ٹیسٹ ہے');
    expect(t, contains('Tasks\n- [ ] one\n- [ ] two'));
    expect(t, contains('یہ ایک ٹیسٹ ہے'));
  });

  test('any is false only when every section is off', () {
    expect(const ShareSections().any, isTrue);
    expect(
      const ShareSections(summary: false, tasks: false, transcript: false).any,
      isFalse,
    );
  });

  test('done tasks are shared as - [x] and open ones as - [ ]', () {
    final t = text(tasks: '[x] Buy milk\nCall Sam\n\n[x] Pay rent');
    expect(
      t,
      contains('Tasks\n- [x] Buy milk\n- [ ] Call Sam\n- [x] Pay rent'),
    );
  });

  test('a task that only has the marker is not shared', () {
    expect(text(tasks: '[x] '), isNot(contains('Tasks')));
  });
}
