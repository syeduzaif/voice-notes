/// Display helpers for notes. Pure functions so they are easy to test.
///
/// Titles are derived when shown, not stored. `Notes.title` is reserved for a
/// title the user types later: when it is not empty it always wins.
library;

const untitledNote = 'Untitled note';
const _maxTitleChars = 60;
const _minClauseChars = 20;

final _leadingMarks = RegExp(r'^[\s#>*\-•\d.)]+');
final _firstSentence = RegExp(r'^.*?[.!?](?=\s|$)');

/// The title to show for a note.
///
/// Order: a title the user set, the first line (first sentence if the line is
/// long) of the summary, the first words of the transcript, then
/// "Untitled note". Long titles are cut at [maxChars]: the list keeps the
/// short default, the note screen passes a larger limit because it can wrap.
String noteTitle({
  required String title,
  required String summary,
  required String transcript,
  int maxChars = _maxTitleChars,
}) {
  final own = title.trim();
  if (own.isNotEmpty) return own;
  return _fromText(summary, maxChars) ??
      _fromText(transcript, maxChars) ??
      untitledNote;
}

String? _fromText(String text, int maxChars) {
  for (final raw in text.split('\n')) {
    var line = raw
        .replaceFirst(_leadingMarks, '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (line.isEmpty) continue;
    final sentence = _firstSentence.stringMatch(line);
    if (sentence != null && sentence.length >= 8) line = sentence;
    return _shorten(line, maxChars);
  }
  return null;
}

String _shorten(String line, int maxChars) {
  // Drop a trailing full stop so "Call the bank." reads as a title.
  final s = line.endsWith('.') ? line.substring(0, line.length - 1) : line;
  if (s.length <= maxChars) return s;
  // Too long: prefer ending at the first clause (comma or semicolon) so the
  // title reads as a complete thought, not a chopped one.
  final clause = RegExp(r'[,;]')
      .allMatches(s)
      .map((m) => m.start)
      .firstWhere(
        (i) => i >= _minClauseChars && i <= maxChars,
        orElse: () => -1,
      );
  if (clause != -1) return s.substring(0, clause).trimRight();
  final cut = s.substring(0, maxChars);
  final space = cut.lastIndexOf(' ');
  final base = space > maxChars ~/ 2 ? cut.substring(0, space) : cut;
  return '$base...';
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
];

String _time(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// "Today 3:18 PM", "Yesterday 9:05 AM"; older notes get a short date
/// ("12 Nov", or "12 Nov 2025" in another year).
/// [now] is a parameter so tests do not depend on the clock.
String friendlyDate(DateTime when, {required DateTime now}) {
  final d = when.toLocal();
  final n = now.toLocal();
  final days = DateTime(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (days == 0) return 'Today ${_time(d)}';
  if (days == 1) return 'Yesterday ${_time(d)}';
  final date = '${d.day} ${_months[d.month - 1]}';
  return d.year == n.year ? date : '$date ${d.year}';
}
