# Voice Notes: decision log

One entry per product decision, newest at the bottom. Each entry: problem, options, decision, why, acceptance, risks.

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

## D-009: v1.0 scope is eight features, privacy line unchanged   (2026-12-05, decided)
Problem:   The backlog had many open items; the app must feel complete without
           growing past what can be built and tested overnight.
Options:   (a) ship the backlog as is; (b) a fixed set of eight ordered
           features (`prd-v1.md`, "Build order"); (c) add cloud or reminders.
Decision:  (b). Order: redesign, settings, first run, edit title, tick tasks,
           error states, storage management, accuracy set.
Why:       Visual foundation first because a designer specifies it and every
           screen inherits it. Settings before first run because the model
           choice needs a store. Reminders, sync and analytics break the
           privacy line and are excluded (D-016).
Acceptance: `prd-v1.md` lists each feature with testable criteria.
Risks:     Eight features is ambitious; items 7 and 8 can slip without harming
           the first-impression goal.

## D-010: Dark mode follows the system; user override lives in settings   (2026-12-05, decided)
Decision:  Feature 1 sets `ThemeMode.system`. Feature 2 adds System/Light/Dark.
Why:       Zero-config default, no extra store needed in feature 1.
Acceptance: Theme tests in features 1 and 2.
Risks:     REVIEW: seed color. Theme is deepOrange but the icon preview is
           teal (backlog). Default: keep the current theme seed until the owner
           chooses; the designer may propose a palette, applied only through
           `AppTheme` so it is one-line to change.

## D-011: Default summary model is Better (1.5B); Quick (0.5B) is offered   (2026-12-05, decided)
Problem:   First run must choose a default for a 470 MB vs 1.1 GB download.
Options:   (a) default Quick; (b) default Better; (c) no default.
Decision:  (b), preselected, with the size shown and a Skip option. Speech model
           (about 78 MB) is always needed for transcription.
Why:       README: 0.5B ignored the format and produced junk tasks; 1.5B was
           faithful. The user sees the size before any download and nothing
           starts without a tap. We give up: slower first setup on weak
           connections.
Acceptance: Feature 3 criteria 2 to 3.
Risks:     Store listing wording stays accurate (it already names both sizes).
           REVIEW: owner may prefer Quick as default for storage-limited phones.

## D-012: Settings stored in a Drift table (schema v4), not shared_preferences   (2026-12-05, decided)
Problem:   Preferences and the first-run flag need persistence.
Options:   (a) add `shared_preferences`; (b) new `AppSettings` key/value table
           in v4; (c) a JSON file.
Decision:  (b), with a tested migration. Settings are not part of backups.
Why:       No new dependency or APK growth, one store, and the migration is
           additive. We give up: a small schema change that must keep the v3
           upgrade test green. Preferences stay per phone on purpose.
Acceptance: Feature 2 criteria 1 and 6.
Risks:     Data safety rule 8 applies: bump, migration test, no row touched.

## D-013: Task completion stored as a `[x] ` line prefix in `tasks`   (2026-12-05, decided)
Problem:   Ticking tasks needs persistence; a column or table means more schema.
Options:   (a) new table of tasks (v5, backup v2); (b) prefix marker in the
           existing one-task-per-line text; (c) separate "done indexes" column.
Decision:  (b).
Why:       No migration, backups and FTS keep working, old backups import as
           all open. We give up: a new summary clears ticks (stated in the
           confirmation), and a literal task starting with "[x] " is ambiguous
           (tested; the parser treats only a leading marker as done).
Acceptance: Feature 5 criteria.
Risks:     Privacy none. If tasks later need dates or reminders, move to a
           table deliberately.

## D-014: Deleting a recording keeps the text   (2026-12-05, decided)
Decision:  Storage screen can remove a note's audio, set `audioPath` null, keep
           transcript, summary and tasks, after a confirm naming the size.
Why:       Audio is the largest per-note cost; users may want text only.
           Audio is not in backups (README), so this changes nothing there.
Acceptance: Feature 7 criterion 4.
Risks:     Re-transcribing that note is no longer possible; the confirm says so.

## D-015: Accuracy measured on synthetic transcripts, fuzzy match documented   (2026-12-05, decided)
Decision:  Fixtures are written transcripts (no recordings, no personal data).
           Scorer matches tasks case and punctuation insensitively; the
           threshold is documented in the scorer. Real-model runs are manual on
           the phone and pasted into the README as measured.
Why:       CI cannot run llama; synthetic data keeps privacy clean.
Acceptance: Feature 8 criteria. Risks: Synthetic text is easier than real
           speech; the README must say so.

## D-016: Excluded features and privacy-safe alternatives   (2026-12-05, decided)
Decision:  Not built: task reminders (needs notification permission; REVIEW:
           alternative is an in-app "open tasks" list only, Later), cloud
           sync or backup (use the encrypted file export), crash reporting
           (errors stay on screen), Wi-Fi-only downloads (needs a connectivity
           permission; alternative is advice text), update checks (network),
           analytics-based success measures (use hand-counted closed tests).
Why:       Charter rule 5. Acceptance: no feature in `prd-v1.md` introduces a
           permission or network call. Risks: Some users expect reminders.

## D-017: Remove Urdu from the language list   (2026-12-06, decided by owner)
Problem:   Urdu was offered as "experimental" but the default model mostly
           returned English or little text for Urdu speech (README spike
           results), so the choice promised something the app could not do.
Options:   (1) keep it labelled experimental; (2) hide the choice, keep the
           right-to-left display; (3) remove all Urdu handling too.
Decision:  Option 2. The owner asked to remove Urdu from the app.
Why:       It makes the product honest and English only. Right-to-left
           display and search stay because notes already exist in Urdu and
           removing them would break those notes. A stored Urdu choice reads
           back as Auto.
Acceptance: the language sheet shows Auto and English only (widget test); a
           stored "urdu" value loads as Auto (repository test).
Risks:     Auto can still detect other languages: unmeasured, not advertised.
           Option 3 stays open if Urdu text should be unsupported entirely.

## D-018: Open the privacy policy link without a link package   (2026-12-06, decided by owner)
Problem:   The Privacy policy row in Settings showed the address as plain text,
           so nobody could tap it. The owner asked for a tappable link.
Options:   (1) `url_launcher`: standard, but `test/privacy_test.dart` forbids it
           (a deliberate rule from the overnight charter: no network-related
           packages) and it would reverse that rule; (2) a small Android view
           intent through a method channel: no package, no permission;
           (3) copy the address only: not a link.
Decision:  Option 2, with copy-to-clipboard as the fallback when no browser can
           open it. Only `https://` addresses are accepted, on both the Dart and
           the Kotlin side.
Why:       It does what was asked and keeps the privacy test and the "no new
           package" rule intact. Cost: about 25 lines of Android code to
           maintain, and iOS (not shipped) would need its own handler.
Acceptance: widget tests for the open, the copy fallback and the https-only
           rule. Confirmed on the Motorola (8 Dec 2026): a tap on the row opened
           the policy page in Chrome. The copy fallback is tested only in
           widget tests, not on a phone.
Risks:     The app makes no network request itself; the browser does, only when
           the user taps. The policy text ("The app makes no other network
           requests") stays true. No new permission.

