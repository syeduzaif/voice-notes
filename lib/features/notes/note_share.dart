/// Plain-text layout used to copy or share a note. Pure, so it is easy to test.
library;

import 'note_format.dart';
import 'task_list.dart';

/// Which parts of a note go into the text. The title and date line is always
/// there.
class ShareSections {
  const ShareSections({
    this.summary = true,
    this.tasks = true,
    this.transcript = true,
  });

  final bool summary;
  final bool tasks;
  final bool transcript;

  bool get any => summary || tasks || transcript;

  ShareSections copyWith({bool? summary, bool? tasks, bool? transcript}) =>
      ShareSections(
        summary: summary ?? this.summary,
        tasks: tasks ?? this.tasks,
        transcript: transcript ?? this.transcript,
      );
}

/// Layout (no Markdown, readable in any app):
///
///     Title
///     Today 3:18 PM
///
///     Summary
///     ...
///
///     Tasks
///     - [ ] one
///     - [x] two
///
///     Transcript
///     ...
///
/// Empty or unselected sections are left out. [tasks] is the stored form, one
/// task per line; a finished task (`[x] ` prefix) is shared as `- [x] item`,
/// an open one as `- [ ] item` (D-007 amended by D-013).
String noteShareText({
  required String title,
  required String summary,
  required String tasks,
  required String transcript,
  required DateTime createdAt,
  required DateTime now,
  ShareSections include = const ShareSections(),
}) {
  final parts = <String>[
    '${noteTitle(title: title, summary: summary, transcript: transcript)}\n'
        '${friendlyDate(createdAt, now: now)}',
  ];
  final s = summary.trim();
  if (include.summary && s.isNotEmpty) parts.add('Summary\n$s');
  final taskItems = parseTasks(tasks);
  if (include.tasks && taskItems.isNotEmpty) {
    final lines = taskItems.map((t) => '- ${t.done ? '[x]' : '[ ]'} ${t.text}');
    parts.add('Tasks\n${lines.join('\n')}');
  }
  final t = transcript.trim();
  if (include.transcript && t.isNotEmpty) parts.add('Transcript\n$t');
  return parts.join('\n\n');
}
