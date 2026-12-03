/// Result of parsing a model reply into a summary and task list.
class ParsedSummary {
  const ParsedSummary({required this.summary, required this.tasks});

  final String summary;
  final List<String> tasks;
}

final _summaryMarker = RegExp(r'summary\s*:', caseSensitive: false);
final _tasksMarker = RegExp(r'tasks?\s*:', caseSensitive: false);
final _bullet = RegExp(r'^\s*(?:[-*•]|\d+[.)])\s*');

/// Small models do not follow a format reliably, so this accepts the format we
/// ask for (`SUMMARY: ...` then `TASKS:` with bullet lines) but degrades to
/// "whole reply is the summary" instead of failing.
ParsedSummary parseSummaryResponse(String raw, {int maxTasks = 8}) {
  final text = raw.trim();
  if (text.isEmpty) return const ParsedSummary(summary: '', tasks: []);

  final tasksAt = _tasksMarker.firstMatch(text);
  final summaryAt = _summaryMarker.firstMatch(text);

  final summaryStart = summaryAt?.end ?? 0;
  final summaryEnd = (tasksAt != null && tasksAt.start >= summaryStart)
      ? tasksAt.start
      : text.length;
  final summary = text
      .substring(summaryStart, summaryEnd)
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  final tasks = <String>[];
  if (tasksAt != null) {
    for (final line in text.substring(tasksAt.end).split('\n')) {
      final task = line.replaceFirst(_bullet, '').trim();
      if (task.isEmpty) continue;
      if (RegExp(
        r'^(none|n/a|no tasks?)\.?$',
        caseSensitive: false,
      ).hasMatch(task)) {
        continue;
      }
      tasks.add(task);
      if (tasks.length >= maxTasks) break;
    }
  }
  return ParsedSummary(summary: summary, tasks: tasks);
}
