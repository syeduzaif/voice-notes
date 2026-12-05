import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/notes/task_list.dart';

void main() {
  group('parseTasks', () {
    test('open line', () {
      expect(parseTasks('Buy milk'), [
        const TaskItem(text: 'Buy milk', done: false),
      ]);
    });

    test('done line', () {
      expect(parseTasks('[x] Buy milk'), [
        const TaskItem(text: 'Buy milk', done: true),
      ]);
    });

    test('mixed, in order', () {
      expect(parseTasks('a\n[x] b\nc').map((t) => t.done), [
        false,
        true,
        false,
      ]);
    });

    test('blank lines and an empty column give no tasks', () {
      expect(parseTasks(''), isEmpty);
      expect(parseTasks('a\n\n  \n[x] \nb').map((t) => t.text), ['a', 'b']);
    });

    test('Urdu text', () {
      final t = parseTasks(
        '[x] \u062F\u0648\u062F\u06BE\n\u0686\u0627\u0626\u06D2',
      );
      expect(
        t.first,
        const TaskItem(text: '\u062F\u0648\u062F\u06BE', done: true),
      );
      expect(t.last.done, isFalse);
    });

    test('a literal [x] inside the text, not at the start, stays text', () {
      expect(parseTasks('Send [x] form'), [
        const TaskItem(text: 'Send [x] form', done: false),
      ]);
      expect(parseTasks('[x]no space').single.done, isFalse);
      expect(parseTasks(' [x] indented').single.done, isFalse);
    });

    test('duplicate lines are separate tasks', () {
      expect(parseTasks('a\na').length, 2);
    });
  });

  group('withTaskDone', () {
    test('ticks only the chosen line', () {
      expect(withTaskDone('a\nb\nc', 1, true), 'a\n[x] b\nc');
    });

    test('unticking restores the original text byte for byte', () {
      const original = 'a\n  b with  spaces \nc';
      final ticked = withTaskDone(original, 1, true)!;
      expect(withTaskDone(ticked, 1, false), original);
    });

    test('index counts tasks, not blank lines', () {
      expect(withTaskDone('a\n\nb', 1, true), 'a\n\n[x] b');
    });

    test('duplicates: only the chosen one changes', () {
      expect(withTaskDone('a\na', 1, true), 'a\n[x] a');
    });

    test('same state returns the text unchanged', () {
      expect(withTaskDone('[x] a', 0, true), '[x] a');
      expect(withTaskDone('a', 0, false), 'a');
    });

    test('bad index gives null', () {
      expect(withTaskDone('a', 1, true), isNull);
      expect(withTaskDone('a', -1, true), isNull);
      expect(withTaskDone('', 0, true), isNull);
    });
  });

  test('doneCount', () {
    expect(doneCount(parseTasks('[x] a\nb\n[x] c')), 2);
  });

  test('summary tasks never arrive ticked', () {
    expect(storedTasksFromSummary(['[x] a', 'b']), 'a\nb');
    expect(storedTasksFromSummary(const []), '');
  });
}
