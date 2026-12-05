/// Tasks as stored in `Notes.tasks`: one task per line, a finished task has
/// the prefix `[x] ` (D-013). Pure parser and writer; the repository and the
/// screen share them so the indexes always agree.
library;

/// Marker in front of a finished task's line.
const String kDonePrefix = '[x] ';

class TaskItem {
  const TaskItem({required this.text, required this.done});

  /// The task without the marker, trimmed.
  final String text;
  final bool done;

  @override
  bool operator ==(Object other) =>
      other is TaskItem && other.text == text && other.done == done;

  @override
  int get hashCode => Object.hash(text, done);

  @override
  String toString() => 'TaskItem(${done ? 'x' : ' '} $text)';
}

class _Entry {
  const _Entry(this.line, this.item);
  final int line;
  final TaskItem item;
}

List<_Entry> _entries(String stored) {
  final lines = stored.split('\n');
  final out = <_Entry>[];
  for (var i = 0; i < lines.length; i++) {
    final raw = lines[i];
    final done = raw.startsWith(kDonePrefix);
    final text = (done ? raw.substring(kDonePrefix.length) : raw).trim();
    // Blank lines (and a marker with no text) are not tasks.
    if (text.isEmpty) continue;
    out.add(_Entry(i, TaskItem(text: text, done: done)));
  }
  return out;
}

/// The tasks in [stored], in order. Only a marker at the very start of a line
/// counts as done, so "[x]" inside a task's text is just text.
List<TaskItem> parseTasks(String stored) => [
  for (final e in _entries(stored)) e.item,
];

/// How many tasks are done.
int doneCount(List<TaskItem> tasks) => tasks.where((t) => t.done).length;

/// [stored] with task [index] (position in [parseTasks]) set to [done], or
/// null when the index does not exist. Only that line changes; unticking
/// restores the line as it was before ticking. Setting the state a task
/// already has returns [stored] unchanged.
String? withTaskDone(String stored, int index, bool done) {
  final entries = _entries(stored);
  if (index < 0 || index >= entries.length) return null;
  final e = entries[index];
  if (e.item.done == done) return stored;
  final lines = stored.split('\n');
  final raw = lines[e.line];
  lines[e.line] = done ? '$kDonePrefix$raw' : raw.substring(kDonePrefix.length);
  return lines.join('\n');
}

/// Tasks from a summary model, as stored lines: a task that happens to start
/// with the done marker must not arrive already ticked (a new summary always
/// starts with every task open).
String storedTasksFromSummary(List<String> tasks) => tasks
    .map((t) => t.startsWith(kDonePrefix) ? t.substring(kDonePrefix.length) : t)
    .join('\n');
