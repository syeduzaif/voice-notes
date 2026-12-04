# Voice Notes: decision log

One entry per product decision, newest at the bottom. Format is in
`.claude/agents/product-department.md`.

## D-001: English first, Urdu experimental   (2026-12-04, decided)
Problem:   The default small speech model mostly returned English for Urdu or
           mixed speech, and the larger model ran slower than real time
           (see README spike results).
Options:   (a) advertise English and Urdu; (b) English first, Urdu experimental;
           (c) hide Urdu.
Decision:  (b).
Why:       Claiming Urdu would mislead users and reviewers; hiding it removes a
           feature some users want to try.
Acceptance: Store listing and README say English first and Urdu experimental.
Risks:     None for privacy; a small expectation risk if users try Urdu.

## D-002: Note titles are derived at display time   (2026-12-05, decided)
Problem:   Every note shows "Untitled note", so the list cannot be scanned.
           Evidence: `notes_page.dart` fell back to it for every note because
           nothing ever sets `Notes.title`.
Options:   (a) store a generated title when the summary or transcript is saved;
           (b) derive it when shown, keep `title` for a user-typed title;
           (c) ask the model for a title (extra on-device run, slower).
Decision:  (b). `noteTitle()` returns the user's title if set, else the first
           line (first sentence, max 60 chars) of the summary, else the first
           words of the transcript, else "Untitled note".
Why:       No migration, no schema change, backups and search are untouched.
           A stored title would go stale when the summary is regenerated and
           would blur "user typed it" with "we guessed it". Delete erases the
           text, so nothing is left to derive from (tombstone behavior kept).
           We give up: search does not match a derived title as such, but it
           already matches the summary and transcript it comes from.
Acceptance: `test/features/notes/note_format_test.dart` covers the order,
           truncation, Urdu text, user-title priority, "title column stays
           empty" and "deleted note derives Untitled".
Risks:     Privacy none. A future rename feature must write to `title`; an
           empty string means "derive again".

## D-003: Friendly dates, calendar-day based   (2026-12-05, decided)
Problem:   Raw ISO strings ("2026-12-05T15:18:00.000") on list and note screen.
Options:   (a) add the `intl` package; (b) small local formatter; (c) system
           `MaterialLocalizations`.
Decision:  (b). "Today 3:18 PM", "Yesterday 9:05 AM", "12 Nov", "12 Nov 2025".
Why:       No new dependency and no APK growth. English first (D-001), so a
           fixed English 12-hour format is consistent. Yesterday is by calendar
           day. We give up: locale-aware formats and 24-hour phones.
Acceptance: `friendlyDate` tests incl. midnight edge and other-year dates.
Risks:     None for privacy. Revisit with localization if non-English UI comes.
