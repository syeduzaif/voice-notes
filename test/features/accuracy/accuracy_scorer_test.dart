import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/accuracy/accuracy_fixtures.dart';
import 'package:voice_notes_local/features/accuracy/accuracy_scorer.dart';

const _fixture = AccuracyFixture(
  id: 'f',
  transcript: 'buy milk and call the dentist',
  expectedSummaryKeywords: ['milk', 'dentist'],
  expectedTasks: ['Buy milk', 'Call the dentist'],
  mustNotInvent: ['pharmacy'],
);

const _none = AccuracyFixture(
  id: 'none',
  transcript: 'a calm sunny day',
  expectedTasks: [],
  expectedSummaryKeywords: ['sunny'],
);

void main() {
  group('normalizeText', () {
    test('ignores case, punctuation, spaces and a leading mark', () {
      expect(normalizeText('  [x] Buy   MILK!! '), 'buy milk');
      expect(normalizeText('- [ ] Call, the dentist.'), 'call the dentist');
      expect(normalizeText("Don't forget"), 'dont forget');
    });
  });

  group('wordErrorRate', () {
    test('identical text is 0, whatever the case or punctuation', () {
      expect(wordErrorRate('Buy milk, please.', 'buy MILK please'), 0);
    });
    test('one substitution in four words is 0.25', () {
      expect(wordErrorRate('one two three four', 'one two tree four'), 0.25);
    });
    test('deletion and insertion each cost one', () {
      expect(wordErrorRate('a b c d', 'a b c'), 0.25);
      expect(wordErrorRate('a b c d', 'a b x c d'), 0.25);
    });
    test('can exceed 1 and handles empty text', () {
      expect(wordErrorRate('a', 'x y z'), 3);
      expect(wordErrorRate('', ''), 0);
      expect(wordErrorRate('', 'noise'), 1);
      expect(wordErrorRate('a b', ''), 1);
    });
  });

  group('taskSimilarity and the threshold', () {
    test('stop words and plurals do not matter', () {
      expect(taskSimilarity('Call the dentist', 'call dentist'), 1);
      expect(taskSimilarity('Buy batteries', 'buy battery'), lessThan(1));
      expect(taskSimilarity('Water the plants', 'Water plant'), 1);
    });
    test('threshold is documented as 0.6', () {
      expect(kTaskMatchThreshold, 0.6);
      // 0.8: matches. 0.5: does not.
      expect(taskSimilarity('Call the dentist', 'Call dentist now'), 0.8);
      expect(taskSimilarity('Buy milk', 'Buy batteries'), 0.5);
      expect(matchTasks(['Buy milk'], ['Call dentist now']), 0);
      expect(matchTasks(['Call the dentist'], ['Call dentist now']), 1);
      expect(matchTasks(['Buy milk'], ['Buy batteries']), 0);
    });
    test('matching is one to one', () {
      expect(matchTasks(['Buy milk'], ['Buy milk', 'buy milk!']), 1);
    });
  });

  group('scoreFixture', () {
    test('perfect output: recall 1.0, nothing invented', () {
      final s = scoreFixture(
        _fixture,
        const AccuracyOutput(
          summary: 'Milk and the dentist.',
          tasks: ['buy milk', '[x] CALL THE DENTIST.'],
        ),
      );
      expect(s.taskRecall, 1);
      expect(s.invented, 0);
      expect(s.keywordRecall, 1);
      expect(s.passed, isTrue);
    });

    test('half of the tasks gives recall 0.5', () {
      final s = scoreFixture(
        _fixture,
        const AccuracyOutput(summary: 'milk', tasks: ['Buy milk']),
      );
      expect(s.taskRecall, 0.5);
      expect(s.invented, 0);
      expect(s.keywordRecall, 0.5);
      expect(s.passed, isFalse);
    });

    test('an extra task counts as invented', () {
      final s = scoreFixture(
        _fixture,
        const AccuracyOutput(
          summary: 'x',
          tasks: ['Buy milk', 'Call the dentist', 'Wash the car'],
        ),
      );
      expect(s.taskRecall, 1);
      expect(s.invented, 1);
      expect(s.passed, isFalse);
    });

    test('a note with no tasks: invented tasks fail, none passes', () {
      final bad = scoreFixture(
        _none,
        const AccuracyOutput(summary: 'sunny', tasks: ['Enjoy the sun']),
      );
      expect(bad.taskRecall, 1, reason: 'nothing was expected to be found');
      expect(bad.invented, 1);
      expect(bad.passed, isFalse);
      final good = scoreFixture(
        _none,
        const AccuracyOutput(summary: 'A sunny day.', tasks: []),
      );
      expect(good.passed, isTrue);
    });

    test('a forbidden word in the summary or tasks fails the fixture', () {
      final s = scoreFixture(
        _fixture,
        const AccuracyOutput(
          summary: 'Milk, then the Pharmacy.',
          tasks: ['Buy milk', 'Call the dentist'],
        ),
      );
      expect(s.forbiddenHits, ['pharmacy']);
      expect(s.passed, isFalse);
    });

    test('a forbidden word inside a longer word is not a hit', () {
      final s = scoreFixture(
        _fixture,
        const AccuracyOutput(
          summary: 'pharmacyx',
          tasks: ['Buy milk', 'Call the dentist'],
        ),
      );
      expect(s.forbiddenHits, isEmpty);
    });

    test('word error rate only with a transcript', () {
      final without = scoreFixture(
        _fixture,
        const AccuracyOutput(summary: '', tasks: []),
      );
      expect(without.wer, isNull);
      final withText = scoreFixture(
        _fixture,
        const AccuracyOutput(
          summary: '',
          tasks: [],
          transcript: 'buy milk and call the dentist',
        ),
      );
      expect(withText.wer, 0);
    });

    test('a raw model reply is parsed like the app parses it', () {
      final o = AccuracyOutput.fromReply(
        'SUMMARY: Milk and the dentist.\nTASKS:\n- Buy milk\n- Call the dentist',
      );
      expect(scoreFixture(_fixture, o).passed, isTrue);
      final none = AccuracyOutput.fromReply(
        'SUMMARY: A sunny day.\nTASKS:\n- none',
      );
      expect(scoreFixture(_none, none).passed, isTrue);
    });
  });

  group('report', () {
    test('totals and a Markdown row; unmeasured cells say so', () {
      final report = AccuracyReport([
        scoreFixture(
          _fixture,
          const AccuracyOutput(summary: 'milk', tasks: ['Buy milk']),
        ),
        scoreFixture(
          _none,
          const AccuracyOutput(summary: 'sunny', tasks: ['Go out']),
        ),
      ]);
      expect(report.fixtures, 2);
      expect(report.taskRecall, 0.5);
      expect(report.invented, 1);
      expect(report.noTaskFailures, 1);
      expect(report.meanWer, isNull);
      final row = markdownRow('Better (1.5B)', report);
      expect(row, '| Better (1.5B) | 2 | not measured | 67% | 50% | 1 | 1 |');
      expect(
        markdownRow('Quick', null),
        contains('not measured | not measured'),
      );
      final table = markdownTable({'Better (1.5B)': report, 'Quick': null});
      expect(table.split('\n'), hasLength(4));
      expect(table, startsWith('| Model |'));
    });

    test(
      'results file: reply and summary forms, missing fixtures not scored',
      () {
        final (model, outputs) = parseResults('''
{"model": "Test", "outputs": {
  "f": {"reply": "SUMMARY: milk dentist\\nTASKS:\\n- Buy milk\\n- Call the dentist",
        "transcript": "buy milk and call the dentist"},
  "other": {"summary": "x", "tasks": ["a", 3]}
}}''');
        expect(model, 'Test');
        expect(outputs['other']!.tasks, ['a', '3']);
        final missing = <String>[];
        final report = scoreAll([_fixture, _none], outputs, missing: missing);
        expect(report.fixtures, 1);
        expect(missing, ['none']);
        expect(report.taskRecall, 1);
        expect(report.meanWer, 0);
      },
    );
  });
}
