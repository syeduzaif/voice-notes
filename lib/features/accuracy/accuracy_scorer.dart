/// Scores summaries, tasks and transcripts against a fixed synthetic set
/// (PRD v1 feature 8, decision D-015). Pure Dart: no Flutter, no network, no
/// files. The real models are run by hand on the phone and their output is fed
/// in here (see docs/qa/accuracy.md); nothing in this file measures a model.
library;

import '../summarization/summary_parser.dart';

/// Two tasks match when their [taskSimilarity] is at least this (D-015).
///
/// 0.6 on the Dice score of the content words means: "Call the dentist" and
/// "Call dentist now" match (0.8), "Buy milk" and "Buy batteries" do not
/// (0.5). A pair with one shared word out of two each is therefore not a
/// match; reworded tasks that share fewer than 60 percent of their content
/// words count as one missed and one invented task. That is deliberate: a
/// strict threshold under-reports rather than over-reports accuracy.
const double kTaskMatchThreshold = 0.6;

/// Words that carry no task meaning. Removed before tasks are compared.
const Set<String> _stopWords = {
  'a',
  'an',
  'the',
  'to',
  'and',
  'or',
  'of',
  'on',
  'in',
  'at',
  'for',
  'my',
  'me',
  'i',
  'we',
  'it',
  'is',
  'that',
  'this',
  'up',
  'with',
  'some',
  'also',
  'then',
  'please',
  'need',
  'needs',
  'should',
  'must',
  'have',
  'has',
  'remember',
  'dont',
  'forget',
};

final RegExp _leadingMark = RegExp(r'^\s*(?:[-*•]\s*)?(?:\[[ xX]\]\s*)?');
final RegExp _punct = RegExp(r'[^\p{L}\p{N}\s]', unicode: true);
final RegExp _spaces = RegExp(r'\s+');

/// Lower case, without a leading bullet or "[x] " / "[ ] ", without
/// punctuation, single spaces. Apostrophes are dropped ("don't" -> "dont").
String normalizeText(String s) => s
    .replaceFirst(_leadingMark, '')
    .toLowerCase()
    .replaceAll(RegExp(r"['’]"), '')
    .replaceAll(_punct, ' ')
    .replaceAll(_spaces, ' ')
    .trim();

List<String> _words(String s) {
  final n = normalizeText(s);
  return n.isEmpty ? const [] : n.split(' ');
}

/// Word error rate: word-level edit distance (substitutions, deletions and
/// insertions) divided by the number of reference words, after
/// [normalizeText]. 0 is perfect; it can exceed 1. An empty reference gives 0
/// for an empty hypothesis and 1 otherwise.
double wordErrorRate(String reference, String hypothesis) {
  final r = _words(reference);
  final h = _words(hypothesis);
  if (r.isEmpty) return h.isEmpty ? 0 : 1;
  var prev = List<int>.generate(h.length + 1, (j) => j);
  for (var i = 1; i <= r.length; i++) {
    final cur = List<int>.filled(h.length + 1, 0)..[0] = i;
    for (var j = 1; j <= h.length; j++) {
      final cost = r[i - 1] == h[j - 1] ? 0 : 1;
      cur[j] = [
        prev[j] + 1,
        cur[j - 1] + 1,
        prev[j - 1] + cost,
      ].reduce((a, b) => a < b ? a : b);
    }
    prev = cur;
  }
  return prev[h.length] / r.length;
}

/// Content words of a task: normalized, stop words removed, a plural "s"
/// stripped from words longer than three letters.
Set<String> _contentWords(String task) => {
  for (final w in _words(task))
    if (!_stopWords.contains(w))
      (w.length > 3 && w.endsWith('s') && !w.endsWith('ss'))
          ? w.substring(0, w.length - 1)
          : w,
};

/// Dice coefficient of the content words of two tasks, 0 to 1:
/// `2 * shared / (words in a + words in b)`. Two tasks with no content words
/// are compared as normalized strings (equal means 1, else 0).
double taskSimilarity(String a, String b) {
  final x = _contentWords(a);
  final y = _contentWords(b);
  if (x.isEmpty && y.isEmpty) {
    return normalizeText(a) == normalizeText(b) ? 1 : 0;
  }
  if (x.isEmpty || y.isEmpty) return 0;
  final shared = x.intersection(y).length;
  return 2 * shared / (x.length + y.length);
}

/// One fixture: a synthetic transcript and what a good summary must contain.
class AccuracyFixture {
  const AccuracyFixture({
    required this.id,
    required this.transcript,
    required this.expectedTasks,
    this.title = '',
    this.expectedSummaryKeywords = const [],
    this.mustNotInvent = const [],
  });

  factory AccuracyFixture.fromJson(Map<String, dynamic> json) {
    List<String> list(String key) => [
      for (final e in (json[key] as List<dynamic>? ?? const [])) e as String,
    ];
    return AccuracyFixture(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      transcript: json['transcript'] as String? ?? '',
      expectedSummaryKeywords: list('expected_summary_keywords'),
      expectedTasks: list('expected_tasks'),
      mustNotInvent: list('must_not_invent'),
    );
  }

  final String id;
  final String title;
  final String transcript;
  final List<String> expectedSummaryKeywords;
  final List<String> expectedTasks;

  /// Words or phrases the transcript never says; the output must not contain
  /// them in its summary or tasks.
  final List<String> mustNotInvent;
}

/// What a model produced for one fixture. [transcript] is only set when the
/// speech model was run too (it enables the word error rate).
class AccuracyOutput {
  const AccuracyOutput({
    required this.summary,
    required this.tasks,
    this.transcript,
  });

  /// From the raw reply of the summary model, parsed the way the app parses it
  /// (`parseSummaryResponse`).
  factory AccuracyOutput.fromReply(String reply, {String? transcript}) {
    final parsed = parseSummaryResponse(reply);
    return AccuracyOutput(
      summary: parsed.summary,
      tasks: parsed.tasks,
      transcript: transcript,
    );
  }

  final String summary;
  final List<String> tasks;
  final String? transcript;
}

/// Score of one fixture.
class FixtureScore {
  const FixtureScore({
    required this.id,
    required this.expectedTasks,
    required this.producedTasks,
    required this.matchedTasks,
    required this.keywordsExpected,
    required this.keywordsFound,
    required this.forbiddenHits,
    this.wer,
  });

  final String id;
  final int expectedTasks;
  final int producedTasks;
  final int matchedTasks;
  final int keywordsExpected;
  final int keywordsFound;

  /// Forbidden words (must_not_invent) found in the summary or tasks.
  final List<String> forbiddenHits;

  /// Word error rate of the transcript, or null when none was given.
  final double? wer;

  /// Tasks produced that match no expected task.
  int get invented => producedTasks - matchedTasks;

  /// 1.0 when no task was expected (nothing to miss).
  double get taskRecall =>
      expectedTasks == 0 ? 1 : matchedTasks / expectedTasks;

  double get keywordRecall =>
      keywordsExpected == 0 ? 1 : keywordsFound / keywordsExpected;

  /// A task fixture passes with every task found and none invented; a fixture
  /// with no tasks passes only when the output has none (invented tasks there
  /// are a failure, not a pass). A forbidden word always fails it.
  bool get passed =>
      invented == 0 && matchedTasks == expectedTasks && forbiddenHits.isEmpty;
}

/// Counts how many of [expected] tasks are matched by [produced], one to one:
/// the best pairs at or above [threshold] first.
int matchTasks(
  List<String> expected,
  List<String> produced, {
  double threshold = kTaskMatchThreshold,
}) {
  final pairs = <(double, int, int)>[];
  for (var i = 0; i < expected.length; i++) {
    for (var j = 0; j < produced.length; j++) {
      final s = taskSimilarity(expected[i], produced[j]);
      if (s >= threshold) pairs.add((s, i, j));
    }
  }
  pairs.sort((a, b) => b.$1.compareTo(a.$1));
  final usedE = <int>{};
  final usedP = <int>{};
  for (final (_, i, j) in pairs) {
    if (usedE.contains(i) || usedP.contains(j)) continue;
    usedE.add(i);
    usedP.add(j);
  }
  return usedP.length;
}

bool _containsPhrase(String normalizedText, String phrase) {
  final p = normalizeText(phrase);
  if (p.isEmpty) return false;
  return ' $normalizedText '.contains(' $p ');
}

FixtureScore scoreFixture(
  AccuracyFixture fixture,
  AccuracyOutput output, {
  double threshold = kTaskMatchThreshold,
}) {
  final summary = normalizeText(output.summary);
  final taskText = normalizeText(output.tasks.join(' '));
  final all = '$summary $taskText';
  final found = fixture.expectedSummaryKeywords
      .where((k) => _containsPhrase(summary, k))
      .length;
  final hits = [
    for (final f in fixture.mustNotInvent)
      if (_containsPhrase(all, f)) f,
  ];
  final said = output.transcript;
  return FixtureScore(
    id: fixture.id,
    expectedTasks: fixture.expectedTasks.length,
    producedTasks: output.tasks.length,
    matchedTasks: matchTasks(
      fixture.expectedTasks,
      output.tasks,
      threshold: threshold,
    ),
    keywordsExpected: fixture.expectedSummaryKeywords.length,
    keywordsFound: found,
    forbiddenHits: hits,
    wer: said == null ? null : wordErrorRate(fixture.transcript, said),
  );
}

/// Totals over many fixtures for one model. Task recall is micro-averaged
/// (matched over expected, over all fixtures), so a fixture with many tasks
/// counts for more. [meanWer] is null when no transcripts were given.
class AccuracyReport {
  AccuracyReport(this.scores);

  final List<FixtureScore> scores;

  int get fixtures => scores.length;
  int get expectedTasks => scores.fold(0, (s, e) => s + e.expectedTasks);
  int get matchedTasks => scores.fold(0, (s, e) => s + e.matchedTasks);
  int get invented => scores.fold(0, (s, e) => s + e.invented);
  int get forbiddenHits => scores.fold(0, (s, e) => s + e.forbiddenHits.length);

  /// Fixtures that expect no tasks but got some.
  int get noTaskFailures =>
      scores.where((s) => s.expectedTasks == 0 && s.invented > 0).length;

  double? get taskRecall =>
      expectedTasks == 0 ? null : matchedTasks / expectedTasks;

  double? get keywordRecall {
    final total = scores.fold(0, (s, e) => s + e.keywordsExpected);
    if (total == 0) return null;
    return scores.fold(0, (s, e) => s + e.keywordsFound) / total;
  }

  double? get meanWer {
    final w = [
      for (final s in scores)
        if (s.wer != null) s.wer!,
    ];
    if (w.isEmpty) return null;
    return w.reduce((a, b) => a + b) / w.length;
  }
}

String _pct(double? v) => v == null ? 'not measured' : '${(v * 100).round()}%';

/// Header and separator of the Markdown table [markdownRow] fills.
const String markdownHeader =
    '| Model | Fixtures | Transcript WER | Summary keywords | Task recall | '
    'Invented tasks | Tasks invented on no-task notes |\n'
    '|---|---|---|---|---|---|---|';

/// One Markdown table row. A cell with nothing behind it says "not measured".
String markdownRow(String model, AccuracyReport? report) {
  if (report == null || report.fixtures == 0) {
    return '| $model | 0 | not measured | not measured | not measured | '
        'not measured | not measured |';
  }
  final wer = report.meanWer;
  return '| $model | ${report.fixtures} | '
      '${wer == null ? 'not measured' : _pct(wer)} | '
      '${_pct(report.keywordRecall)} | ${_pct(report.taskRecall)} | '
      '${report.invented} | ${report.noTaskFailures} |';
}

String markdownTable(Map<String, AccuracyReport?> byModel) => [
  markdownHeader,
  for (final e in byModel.entries) markdownRow(e.key, e.value),
].join('\n');
