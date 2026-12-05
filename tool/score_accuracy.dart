// Scores on-phone model output against the synthetic accuracy fixtures.
//
//   dart run tool/score_accuracy.dart results.json [more.json ...]
//
// Prints a Markdown table (one row per results file) and, per file, the
// fixtures that failed. No network, no Flutter. See docs/qa/accuracy.md.
import 'dart:io';

import 'package:voice_notes_local/features/accuracy/accuracy_fixtures.dart';
import 'package:voice_notes_local/features/accuracy/accuracy_scorer.dart';

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('usage: dart run tool/score_accuracy.dart results.json ...');
    exitCode = 64;
    return;
  }
  final fixtures = loadFixtures('test/fixtures/accuracy');
  final rows = <String, AccuracyReport?>{};
  final notes = StringBuffer();
  for (final path in args) {
    try {
      final (model, outputs) = parseResults(File(path).readAsStringSync());
      final missing = <String>[];
      final report = scoreAll(fixtures, outputs, missing: missing);
      rows[model] = report;
      for (final s in report.scores.where((s) => !s.passed)) {
        notes.writeln(
          '- $model, ${s.id}: matched ${s.matchedTasks} of ${s.expectedTasks} '
          'tasks, invented ${s.invented}'
          '${s.forbiddenHits.isEmpty ? '' : ', forbidden ${s.forbiddenHits}'}',
        );
      }
      if (missing.isNotEmpty) {
        notes.writeln(
          '- $model: no output for ${missing.join(', ')} '
          '(not scored)',
        );
      }
    } on Object catch (_) {
      stderr.writeln('could not read $path as a results file');
      exitCode = 65;
    }
  }
  stdout.writeln(markdownTable(rows));
  if (notes.isNotEmpty) stdout.writeln('\n$notes');
}
