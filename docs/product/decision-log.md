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

## D-004: Edit the transcript in place; keep the old summary but offer "Summarize again"   (2026-12-05, decided)
Problem:   Small Whisper makes mistakes (README spike). A wrong word also feeds
           the summary, tasks and search, and there was no way to fix it.
Options:   (a) after a save, auto-run the summary; (b) leave summary and tasks
           alone, silently; (c) leave them, say they are out of date, and offer
           a "Summarize again" prompt (never automatic).
Decision:  (c). After a saved edit, if a summary or tasks exist, an inline card
           says they were made from the old text, with "Summarize again" and
           "Keep as is". The old summary is not blanked.
Why:       A summary run costs about 10 s and needs the model on the phone. If
           the model is missing, "Summarize again" uses the existing dialog
           that names the size (470 MB or 1.1 GB) and asks first; a download
           never starts by itself. Blanking would destroy a summary the user
           may still want. We give up: the "stale" flag lives only on screen,
           not in the database (a flag needs a schema change). After leaving
           the note, the normal "Summarize again" button is the way back.
           Summaries only read the first 3000 characters (summarizer cap), so
           edits after that point do not change the summary.
Acceptance: `note_detail_page_test.dart`: saving shows the card, runs nothing,
           keeps the old summary; "Summarize again" runs once and replaces it;
           with no model the download dialog appears first and Cancel runs
           nothing; Undo clears the card.
Risks:     Privacy none (no new network use). Summary run keeps battery cost
           only when the user asks.

## D-005: Do not keep the original machine transcript   (2026-12-05, decided)
Problem:   After an edit the machine text is gone. Is that acceptable?
Options:   (a) overwrite, no copy; (b) new column `originalTranscript`
           (schema v4, migration, test, backup format v2, doubles transcript
           bytes in the database and in every backup); (c) overwrite, but
           offer Undo on the save and rely on the recording for a redo.
Decision:  (c), which is (a) plus a snackbar Undo. No schema change; schema
           stays at version 3; backup format unchanged.
Why:       The need is "fix a wrong word", not "audit the model". The original
           is a worse copy of the same words, and the recording is the true
           source. Undo covers the slip right after saving. We give up: no
           "restore original" after the snackbar is gone, and no side by side
           view. Revisit if accuracy measurement ("Measure quality") needs
           before/after pairs; then add the column deliberately in v4.
Acceptance: Schema version stays 3 (`app_database_test.dart` unchanged and
           passing); Undo test in `note_detail_page_test.dart`;
           `notes_repository_test.dart` "expected text" guard.
Risks:     Undo only lasts while the snackbar and page are alive. Note: audio
           is not in backups, so a restored phone cannot redo from audio.

## D-006: Transcript saving rules   (2026-12-05, decided)
Problem:   Edits race with transcription and summary runs, and must reach
           backups and search correctly.
Decision:  All in `NotesRepository`, no schema change:
           - Empty or blank text is not saved (Save disabled, message points to
             Delete). Limit 50,000 characters (about an hour of speech; an
             estimate, not measured). Text is normalized (CRLF to LF, trimmed);
             an unchanged text writes nothing, so `updatedAt` does not move.
           - A deleted note ignores edits (tombstone stays empty).
           - A real edit sets `updatedAt = now`, so backup merge (last writer
             wins) sends it to other phones; the FTS triggers update the index.
           - A finishing transcription uses `fillTranscript`: it only writes
             when the transcript is empty, so it never replaces user text; if
             it did not write, no auto-summary starts.
           - A finishing summary uses `saveSummary(ifTranscript:)`: it is only
             stored if the transcript is still the text it was made from.
           - Editing needs the stored text to equal what editing started from
             (`expected`), so a changed note is not blindly overwritten.
           - Leaving the page with unsaved edits asks "Discard your changes?".
Why:       Guards live in the one SQL write, not in the screen, so any caller
           is safe. We give up: a dropped late summary is not retried
           automatically; the user sees the prompt and taps again.
Acceptance: `notes_repository_test.dart` (group "editing a transcript"),
           `summarization_controller_test.dart` (late summary dropped),
           `transcription_controller_test.dart` (typed text kept),
           `backup_service_test.dart` (edit wins on the other phone).
Risks:     Two phones editing the same note keep only the newer one, as before.

## D-007: Copy and share a note as plain text, user picks the parts   (2026-12-05, decided)
Problem:   Notes cannot leave the app except as an encrypted backup.
Options:   (a) share everything, one tap; (b) a sheet with checkboxes for
           Summary, Tasks and Transcript, then Copy or Share; (c) Markdown or
           file export (backlog, later).
Decision:  (b). Share icon in the note's app bar opens a sheet; title and date
           are always included; only non-empty parts are offered; Copy uses
           the clipboard, Share opens the Android share sheet (`share_plus`,
           already a dependency, no size change). Layout, plain text:
           title, friendly date, blank line, "Summary", "Tasks" (as "- item"
           lines), "Transcript", each separated by a blank line.
Why:       People often want only the tasks or only the summary; the
           transcript can be long or private. The choice makes what leaves the
           phone explicit. We give up: one-tap sharing (two taps) and
           remembered choices.
Acceptance: `note_share_test.dart` (exact layout, omitted sections, Urdu text);
           widget tests: unticking Transcript removes it from the shared text;
           Copy puts the text on the clipboard and shows "Copied".
Risks:     Privacy: the user sends text to an app they choose; the app makes no
           network call. Android shows its own clipboard notice on newer
           versions (not verified on a device).

## D-008: Privacy policy and store listing lines for sharing   (2026-12-05, decided)
Decision:  Policy: the Sharing section keeps "I do not sell, rent or share your
           data" and adds that Copy and Share are user actions; text goes to the
           app the user picks and is then handled by that app. Store listing
           gets one feature bullet. No change to permissions or Data safety
           answers (sharing text by user action is not collection by us; the
           Data safety answer stays "verify" as before).
Acceptance: Both docs updated in the same change.
