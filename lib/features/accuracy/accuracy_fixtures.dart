import 'dart:convert';
import 'dart:io';

import 'accuracy_scorer.dart';

/// Loads every `*.json` fixture in [dir], sorted by file name. Throws
/// [FormatException] naming the file when one is not valid.
List<AccuracyFixture> loadFixtures(String dir) {
  final files =
      Directory(dir)
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return [for (final f in files) _readFixture(f)];
}

AccuracyFixture _readFixture(File f) {
  try {
    return AccuracyFixture.fromJson(
      jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
    );
  } on Object catch (_) {
    throw FormatException('not a valid fixture', f.path);
  }
}

/// Reads a results file: an object with `model` (a name) and `outputs`, a map
/// from fixture id to either `reply` (the raw model reply) or `summary` and
/// `tasks`; `transcript` is optional in both. Returns the model name and the
/// outputs.
(String, Map<String, AccuracyOutput>) parseResults(String jsonText) {
  final json = jsonDecode(jsonText) as Map<String, dynamic>;
  final outputs = <String, AccuracyOutput>{};
  for (final e in (json['outputs'] as Map<String, dynamic>).entries) {
    final o = e.value as Map<String, dynamic>;
    final transcript = o['transcript'] as String?;
    outputs[e.key] = o['reply'] is String
        ? AccuracyOutput.fromReply(o['reply'] as String, transcript: transcript)
        : AccuracyOutput(
            summary: o['summary'] as String? ?? '',
            tasks: [for (final t in (o['tasks'] as List<dynamic>? ?? [])) '$t'],
            transcript: transcript,
          );
  }
  return (json['model'] as String? ?? 'unnamed model', outputs);
}

/// Scores [outputs] against [fixtures]. A fixture with no output is skipped
/// (and listed in [missing] when given), never scored as perfect.
AccuracyReport scoreAll(
  List<AccuracyFixture> fixtures,
  Map<String, AccuracyOutput> outputs, {
  List<String>? missing,
}) {
  final scores = <FixtureScore>[];
  for (final f in fixtures) {
    final o = outputs[f.id];
    if (o == null) {
      missing?.add(f.id);
      continue;
    }
    scores.add(scoreFixture(f, o));
  }
  return AccuracyReport(scores);
}
