/// Rules for a transcript the user edits. Pure, so the screen and the
/// repository apply exactly the same checks.
library;

/// Upper bound for an edited transcript. Roughly an hour of speech; the number
/// is an estimate, not a measurement. The summarizer only reads the first
/// 3000 characters anyway (see `LlamaSummarizer.maxTranscriptChars`).
const int kMaxTranscriptChars = 50000;

/// The text that is stored: Windows line breaks become `\n` and leading or
/// trailing whitespace is dropped, so "same text plus a stray space" is not
/// counted as a change (a change would move `updatedAt` and ripple into backups).
String normalizeTranscript(String raw) => raw.replaceAll('\r\n', '\n').trim();

/// Why an edit cannot be saved, or null when it can.
String? transcriptEditProblem({
  required String original,
  required String text,
}) {
  final next = normalizeTranscript(text);
  if (next.isEmpty) {
    return "A transcript can't be empty. To remove the note, delete it.";
  }
  if (next.length > kMaxTranscriptChars) {
    return 'Too long. The limit is $kMaxTranscriptChars characters.';
  }
  return null;
}

/// True when saving would change the stored text.
bool transcriptChanged({required String original, required String text}) =>
    normalizeTranscript(text) != original;
