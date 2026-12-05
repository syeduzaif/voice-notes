/// Rules for a title the user types. Pure, so the dialog and the repository
/// apply exactly the same checks (they mirror the transcript rules, D-006).
library;

/// Longest stored title, in characters.
const int kMaxTitleChars = 100;

const String titleTooLongMessage =
    'Titles can be up to $kMaxTitleChars characters';

/// The text that is stored: line breaks become spaces and leading or trailing
/// whitespace is dropped. An empty result means "use the derived title".
String normalizeTitle(String raw) =>
    raw.replaceAll(RegExp(r'\r\n|\r|\n'), ' ').trim();

/// Why the title cannot be saved, or null when it can. Empty is fine: it
/// clears the custom title.
String? titleEditProblem(String text) =>
    normalizeTitle(text).length > kMaxTitleChars ? titleTooLongMessage : null;

/// True when saving would change the stored title.
bool titleChanged({required String stored, required String text}) =>
    normalizeTitle(text) != stored;
