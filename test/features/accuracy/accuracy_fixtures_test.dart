import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/accuracy/accuracy_fixtures.dart';
import 'package:voice_notes_local/features/accuracy/accuracy_scorer.dart';

void main() {
  final fixtures = loadFixtures('test/fixtures/accuracy');

  test('12 to 15 fixtures load with unique ids', () {
    expect(fixtures.length, inInclusiveRange(12, 15));
    expect({for (final f in fixtures) f.id}, hasLength(fixtures.length));
  });

  test('each fixture has a transcript, a task list and keywords', () {
    for (final f in fixtures) {
      expect(f.transcript.trim(), isNotEmpty, reason: f.id);
      expect(f.expectedSummaryKeywords, isNotEmpty, reason: f.id);
      expect(f.mustNotInvent, isNotEmpty, reason: f.id);
    }
  });

  test('some fixtures expect no tasks, most expect some', () {
    expect(
      fixtures.where((f) => f.expectedTasks.isEmpty).length,
      greaterThanOrEqualTo(2),
    );
    expect(
      fixtures.where((f) => f.expectedTasks.isNotEmpty).length,
      greaterThanOrEqualTo(10),
    );
  });

  test('keywords come from the transcript; forbidden words do not', () {
    for (final f in fixtures) {
      final said = ' ${normalizeText(f.transcript)} ';
      for (final k in f.expectedSummaryKeywords) {
        expect(said, contains(' ${normalizeText(k)} '), reason: '${f.id}: $k');
      }
      for (final w in f.mustNotInvent) {
        expect(
          said,
          isNot(contains(' ${normalizeText(w)} ')),
          reason: '${f.id}: $w',
        );
      }
    }
  });

  test('a perfect canned reply scores 1.0 and 0 invented on every fixture', () {
    for (final f in fixtures) {
      final reply = StringBuffer(
        'SUMMARY: ${f.expectedSummaryKeywords.join(', ')}.\nTASKS:\n',
      );
      if (f.expectedTasks.isEmpty) {
        reply.writeln('- none');
      } else {
        for (final t in f.expectedTasks) {
          reply.writeln('- $t');
        }
      }
      final s = scoreFixture(
        f,
        AccuracyOutput.fromReply('$reply', transcript: f.transcript),
      );
      expect(s.taskRecall, 1, reason: f.id);
      expect(s.invented, 0, reason: f.id);
      expect(s.keywordRecall, 1, reason: f.id);
      expect(s.wer, 0, reason: f.id);
      expect(s.passed, isTrue, reason: f.id);
    }
  });

  test('every fixture task is a short, plain sentence', () {
    for (final f in fixtures) {
      for (final t in f.expectedTasks) {
        expect(t.split(' ').length, lessThanOrEqualTo(12), reason: t);
      }
    }
  });

  test('fixtures hold no personal data: no emails, phones, links', () {
    final email = RegExp(r'\S+@\S+\.\S+');
    final phone = RegExp(r'\+?\d[\d\s().-]{6,}\d');
    final link = RegExp(r'https?://|www\.', caseSensitive: false);
    for (final f in fixtures) {
      final all = [
        f.title,
        f.transcript,
        ...f.expectedTasks,
        ...f.expectedSummaryKeywords,
        ...f.mustNotInvent,
      ].join('\n');
      expect(email.hasMatch(all), isFalse, reason: f.id);
      expect(phone.hasMatch(all), isFalse, reason: f.id);
      expect(link.hasMatch(all), isFalse, reason: f.id);
    }
  });

  test('the scorer files make no network or process calls', () {
    // Pure Dart: only the parser and (for fixtures) dart:io files/json.
    final src = [
      'lib/features/accuracy/accuracy_scorer.dart',
      'lib/features/accuracy/accuracy_fixtures.dart',
    ];
    for (final path in src) {
      final text = _read(path);
      expect(text, isNot(contains('HttpClient')), reason: path);
      expect(text, isNot(contains('Socket')), reason: path);
      expect(text, isNot(contains('Process.')), reason: path);
      expect(text, isNot(contains('package:flutter')), reason: path);
    }
  });
}

String _read(String path) => File(path).readAsStringSync();
