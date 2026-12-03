import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/summarization/summary_parser.dart';

void main() {
  test('parses the requested format', () {
    final r = parseSummaryResponse(
      'SUMMARY: Call the bank and buy milk.\nTASKS:\n- Call the bank\n- Buy milk',
    );
    expect(r.summary, 'Call the bank and buy milk.');
    expect(r.tasks, ['Call the bank', 'Buy milk']);
  });

  test('accepts other bullet styles and case differences', () {
    final r = parseSummaryResponse(
      'summary: Plan the week.\ntasks:\n1. Book flights\n* Email Sam\n• Pay rent',
    );
    expect(r.tasks, ['Book flights', 'Email Sam', 'Pay rent']);
  });

  test('"none" means no tasks', () {
    for (final none in ['- none', '- None.', '- N/A', '- no tasks']) {
      expect(
        parseSummaryResponse('SUMMARY: Just a thought.\nTASKS:\n$none').tasks,
        isEmpty,
        reason: none,
      );
    }
  });

  test('reply without markers becomes the summary', () {
    final r = parseSummaryResponse('The speaker talks about lunch plans.');
    expect(r.summary, 'The speaker talks about lunch plans.');
    expect(r.tasks, isEmpty);
  });

  test('empty reply gives empty result', () {
    final r = parseSummaryResponse('   ');
    expect(r.summary, isEmpty);
    expect(r.tasks, isEmpty);
  });

  test('summary spanning lines is collapsed and tasks are capped', () {
    final tasks = List.generate(12, (i) => '- t$i').join('\n');
    final r = parseSummaryResponse(
      'SUMMARY: line one\nline two\nTASKS:\n$tasks',
    );
    expect(r.summary, 'line one line two');
    expect(r.tasks, hasLength(8));
  });

  test('keeps Urdu script intact', () {
    final r = parseSummaryResponse(
      'SUMMARY: کل میٹنگ ہے\nTASKS:\n- دودھ خریدنا',
    );
    expect(r.summary, 'کل میٹنگ ہے');
    expect(r.tasks, ['دودھ خریدنا']);
  });
}
