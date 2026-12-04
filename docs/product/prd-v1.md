# Voice Notes: PRD v1.0

Owner: product-manager. Date: 2026-12-05. Vision: `vision.md`. Decisions:
D-009 to D-016 in `decision-log.md`.

## Goal

Make the existing, working loop (record, transcribe, summarize, search, edit,
share, back up) feel complete and trustworthy: a first run that explains itself,
a good-looking list and note screen in light and dark, tasks you can tick,
settings, and honest error states.

## Already shipped (do not rebuild)

Derived titles and friendly dates (D-002, D-003), edit/copy/share transcript
(D-004 to D-008), delete that erases, FTS5 search, encrypted backup and import,
on-device Whisper transcription and Qwen summaries, benchmarks screen.
Schema is v3.

## Hard constraints for every feature

- Privacy line in `docs/overnight/CHARTER.md` rule 5: no analytics, accounts,
  crash reporting, cloud backup, new network calls or new permissions. The only
  network call stays the model download from huggingface.co.
- No new dependency unless unavoidable (rule 7). None is planned.
- Schema changes only with version bump, tested migration, extended
  `test/core/db/app_database_test.dart`. Planned: one change, v3 to v4
  (feature 2).
- Definition of done: `dart format`, `flutter analyze`, `flutter test`.
- Copy is English; Urdu stays experimental (D-001).

## Shared edge cases

Very long notes (50,000-character cap, D-006), deleted notes (empty tombstones),
RTL text, large text scale (200%), screen readers, rotating mid-recording,
app killed mid-download (partial `.part` files never loaded), no internet.

## Feature summaries

Full acceptance criteria are in "Build order" below. Each feature entry there
also lists user story, scope, out of scope and edge cases.

---

## Build order

Each item fits one flutter-developer run, including tests. Do them in order;
later items assume earlier ones.

### 1. Visual redesign foundation

- **User story:** As a user, I open the app and see a clean, readable notes list
  and note screen that match my phone's light or dark setting.
- **Scope:** A central `AppTheme` (light and dark `ColorScheme`, typography,
  spacing tokens, component themes) replacing the inline `ThemeData` in
  `lib/app.dart`; dark mode follows the system (`ThemeMode.system`); restyled
  notes list (title, friendly date, one-line preview, search field), note screen
  (summary, tasks, transcript, audio player, actions) and empty states
  (no notes yet, no search results). Visual details come from the ux-designer
  spec; this item implements it. Keep all current behavior.
- **Out of scope:** user-selectable theme (feature 2), new features, custom
  fonts that add network use or large assets, onboarding (3).
- **Edge cases:** 200% text scale without overflow; very long titles ellipsize;
  Urdu/RTL text aligns correctly; empty search; note with only a transcript.
- **Acceptance criteria:**
  1. `MaterialApp` has `theme`, `darkTheme` and `themeMode` set from `AppTheme`;
     a test pumps the app under `platformBrightness` light and dark and asserts
     different `colorScheme.brightness`.
  2. With zero notes the list shows an empty-state widget with a headline and a
     "Record" call to action (find by key `empty-notes`); with a search that
     matches nothing it shows `empty-search` containing the query.
  3. List rows show derived title, friendly date and a preview; a row with a
     100-character title renders without overflow exceptions at text scale 2.0.
  4. All existing widget tests pass unchanged in behavior (updates to finders
     only, no weakened assertions).
  5. Every tappable icon button has a `tooltip` or `Semantics` label (test
     asserts via `tester.getSemantics`).
  6. Text/background contrast of primary text roles is at least 4.5:1 in both
     themes (unit test computes it from the theme's `ColorScheme`).
- **Privacy note:** None collected. Fonts must be system or bundled, never
  fetched at runtime (no `google_fonts` runtime download).

### 2. Settings store and settings screen

- **User story:** As a user, I can change how the app behaves and see what it
  stores, in one place.
- **Scope:** Drift table `AppSettings` (key, value) in schema v4 with migration
  from v3; `SettingsRepository` and Riverpod provider; settings screen reachable
  from the notes list app bar with: Appearance (System, Light, Dark; wired to
  `themeMode`), Summary model (Quick 0.5B or Better 1.5B, default Better,
  replaces the per-note-screen toggle default only), Transcription language
  (Auto, English, Urdu experimental, default Auto, D-001), Backup (links to
  existing export and import), Benchmarks (existing screen), About (version,
  "No account, no analytics, no tracking", link text to privacy policy
  as the placeholder `[PUBLIC URL]` not a live link, licenses via Flutter
  `showLicensePage`).
- **Out of scope:** storage/model deletion (7), accounts, notifications.
- **Edge cases:** unknown or corrupt setting value falls back to default;
  migration on a v3 database with existing notes; backups do not contain
  settings (device preferences stay on the device, D-012).
- **Acceptance criteria:**
  1. `schemaVersion == 4`; `app_database_test.dart` opens a v3 fixture with
     notes, migrates, asserts every note, sync id and the FTS index are intact
     and `AppSettings` exists and is empty.
  2. Repository returns defaults when empty; set/get round-trip for each key;
     an invalid stored value returns the default.
  3. Choosing Dark in the settings screen changes `themeMode` immediately and the
     choice survives rebuilding the provider container with the same database.
  4. The summary-model and language choices are the defaults used by the
     summarization and transcription controllers when a note is processed
     (provider test overrides the repository and asserts the value read).
  5. The settings screen contains no control or text that mentions an account,
     sign-in, analytics or cloud (test greps the widget text).
  6. Backup export output does not contain any settings key (backup test).
- **Privacy note:** Settings are local preferences only; no identifiers; not
  exported; schema change is additive and non-destructive.

### 3. First run: model choice and download progress

- **User story:** As a new user, I understand what will be downloaded and why,
  pick quick or better quality, and see progress, so I am never surprised by a
  1 GB download.
- **Scope:** A first-run flow shown once (flag in `AppSettings`): (1) welcome
  with the privacy promise in three lines, (2) model choice: Quick (about 470 MB
  summary model) or Better (about 1.1 GB, default; sizes from `ModelDownloader`
  constants), the speech model (about 78 MB) is always downloaded, plus a
  "Skip, set up later" option, (3) download screen with per-file progress bar,
  bytes, Cancel and Retry, Wi-Fi advice text (no connectivity API, no new
  permission), (4) microphone permission explained before the system prompt, then
  land on the empty notes list. The choice is saved to settings (feature 2).
- **Out of scope:** automatic downloads without the choice screen; background
  downloading with notifications (needs a permission); a Wi-Fi-only enforcement.
- **Edge cases:** app killed mid-download (resume restarts the file; `.part` never
  loaded); no internet; low storage; user skips, then later records (existing
  download dialog still appears, D-004); re-run from settings is not needed.
- **Acceptance criteria:**
  1. First launch with an empty settings table shows the flow; a second launch
     goes straight to the notes list (flag persisted).
  2. The choice screen shows both size labels equal to the downloader's declared
     byte sizes formatted in MB or GB; Better is preselected.
  3. Selecting Quick writes the Quick model id to settings; Continue starts only
     the chosen files (fake downloader records requested files; no request is
     made before the user taps Continue).
  4. The progress UI renders fractions from a fake download stream (0, 0.5, 1.0)
     and shows Retry after a thrown error, and Cancel stops the stream and leaves
     no loadable partial file.
  5. "Skip, set up later" reaches the notes list and starts no download.
  6. Permission rationale text is shown before the permission request is invoked
     (fake permission handler call order).
  7. The flow text states "No note content leaves your phone" and "Downloads
     come from huggingface.co".
- **Privacy note:** Still the only network call is the existing model download;
  the user starts it explicitly. IP visibility to huggingface.co is disclosed in
  the flow text, matching the privacy policy.

### 4. Edit note title

- **User story:** As a user, I can rename a note so my list is easy to scan.
- **Scope:** Rename action (pencil in the note app bar, or tapping the title)
  opens a dialog with a text field; saving writes `Notes.title` through a new
  `NotesRepository.renameNote` that reuses D-006 rules; clearing the field
  returns to the derived title (D-002).
- **Out of scope:** schema change; auto-titles by the model; tags.
- **Edge cases:** 100-character limit (documented, enforced); whitespace-only
  equals clear; deleted note ignored; Urdu; unchanged title writes nothing.
- **Acceptance criteria:**
  1. `renameNote` trims, normalizes newlines to spaces, rejects over 100
     characters, writes nothing when unchanged (`updatedAt` unchanged), ignores
     deleted notes, and sets `updatedAt` on a real change.
  2. Empty or whitespace title stores `''` and `noteTitle()` derives again.
  3. List and note screen show the new title after saving; FTS finds the note by
     the new title word (existing triggers).
  4. Backup export then import on a second database carries the title; an older
     note without a title still imports (format unchanged).
  5. Dialog Save is disabled for over-length input and shows the limit message.
- **Privacy note:** Local text only; backup format unchanged.

### 5. Tick-off tasks

- **User story:** As a user, I tick tasks off as I finish them, and the state
  stays after I close the app.
- **Scope:** Render each task as a checkbox row on the note screen; ticking
  persists. Storage keeps the existing `tasks` text column, one task per line;
  a completed task is stored with the prefix `[x] ` and open ones as before
  (D-013). Parser and writer in `lib/features/notes`; a repository method
  `setTaskDone(noteId, index, done)` guarded like D-006 (expected-text check).
  Share text shows `[x]` and `[ ]` markers. A new summary replaces tasks and
  therefore clears ticks (documented in the "Summarize again" confirmation).
- **Out of scope:** due dates, reordering, adding or editing a task by hand,
  reminders (would need notifications permission), schema change.
- **Edge cases:** task text that itself starts with "[x] "; empty tasks column;
  duplicate task lines; a stale index after a concurrent summary; deleted note.
- **Acceptance criteria:**
  1. Parser tests: open line, done line, mixed, blank lines skipped, Urdu text,
     literal "[x]" inside a task not at the start.
  2. Ticking task 2 of 3 changes only that line in the stored column and sets
     `updatedAt`; unticking restores the original line byte for byte.
  3. Widget test: tap checkbox, rebuild from the database, box still ticked;
     ticked text shows strikethrough and a semantic "completed" state.
  4. Ticking while the stored tasks changed since the page read them does not
     write (returns a conflict result and the UI refreshes).
  5. Share/Copy output marks done tasks `- [x] item` and open ones `- [ ] item`
     (updates `note_share_test.dart` expected layout; D-007 amended).
  6. Search finds a ticked task by its words (prefix marker is stripped from
     the FTS view or ignored by the tokenizer; a test asserts a match).
  7. Backup roundtrip preserves ticks; an old backup with plain task lines
     imports as all open.
- **Privacy note:** Local only; no new data kinds.

### 6. Error, offline and permission states

- **User story:** As a user, when something fails I am told what happened and
  what to do, and my notes are safe.
- **Scope:** A small shared `ErrorCard` and copy set, used for: model download
  failed or offline (Retry, "try on Wi-Fi"), not enough storage (shows needed
  size), microphone permission denied or permanently denied (explanation and a
  button to the system app settings page via an intent that needs no permission),
  transcription failed or returned empty (Retry, "Edit text yourself", keep the
  audio), summary failed (Retry; the transcript is untouched), recording failed
  to start, database error on open (plain message, no data wiped), backup import
  errors (wrong passphrase, corrupted file, too new format) already exist and
  must use the same card.
- **Out of scope:** crash reporting or log upload (forbidden); automatic retry
  loops; telemetry.
- **Edge cases:** failure while the screen is closed; repeated retries; partial
  file left behind; unknown exception type falls back to a generic message
  without showing a stack trace to the user.
- **Acceptance criteria:**
  1. For each failure above, a fake service throws and a widget test finds the
     matching `ErrorCard` with its specific message key and an action button.
  2. A failed transcription keeps the audio file and the note, shows Retry, and
     Retry invokes the transcriber once (call count asserted).
  3. A failed summary never changes the transcript text (assert equality
     before and after).
  4. Permanently denied microphone shows the "Open settings" action and starts no
     recording.
  5. Insufficient free space (fake storage provider) blocks the download before
     any bytes are requested and names the required MB.
  6. No error path calls any logging sink that sends data off the device (the
     existing `log.dart` stays local; a test asserts no `http` client is created
     beyond `ModelDownloader`).
  7. Errors never display raw exception text containing file paths.
- **Privacy note:** Error details stay on the device. The app must not add a
  "send report" button.

### 7. Storage and model management

- **User story:** As a user, I can see how much space the app uses and delete
  the downloaded models to free it, then download them again later.
- **Scope:** Settings section "Storage": size of each downloaded model, total
  recordings size and note count; delete a model (confirm dialog naming the size
  and that notes are not affected); re-download uses the feature 3 download UI.
  Optional: delete a note's recording while keeping its text (confirm; D-014).
- **Out of scope:** deleting notes in bulk, cloud storage, auto-cleanup.
- **Edge cases:** model currently in use (block delete until the run ends);
  file missing; partial `.part` files shown and removable; recording shared by
  two notes does not exist, but a missing audio file must not crash.
- **Acceptance criteria:**
  1. Storage screen lists sizes from a fake file system; sizes formatted
     correctly (B, MB, GB).
  2. Deleting a model removes the file (fake FS) and the next summary attempt
     shows the existing download dialog; no note row changes (row count and
     text equal before and after).
  3. Delete is blocked with a message while a transcription or summary is
     running.
  4. Deleting a recording removes the audio file, sets the note's audio path to
     empty, keeps transcript, summary and tasks, and hides the player.
  5. Confirm dialog Cancel deletes nothing.
  6. Stray `.part` files are listed and can be removed.
- **Privacy note:** Deletion is local and real (files removed, not hidden),
  consistent with "delete that erases".

### 8. Fixed accuracy test set

- **User story:** As the owner, I can quote measured summary and task accuracy
  instead of guessing.
- **Scope:** A fixture directory `test/fixtures/accuracy/` with 12 to 15 short
  synthetic transcripts written for this purpose (no real recordings, no personal
  data), each with expected tasks and a must-not-invent list; a pure-Dart scorer
  (`summary_parser` output vs expected: recall, invented count) with unit tests
  that run in CI using canned model outputs, plus a documented manual script to
  run the real model on a phone and paste results into the README table. Update
  README spike section only with measured values; mark the rest unmeasured.
- **Out of scope:** running llama in CI; audio-level word-error-rate; scoring
  Urdu.
- **Edge cases:** whitespace and casing differences; synonym tasks (fuzzy match
  threshold documented, D-015); transcripts with zero tasks.
- **Acceptance criteria:**
  1. At least 12 fixtures load; each has non-empty `transcript` and an
     `expected_tasks` list (possibly empty) validated by a test.
  2. Scorer returns recall 1.0 and 0 invented for a perfect canned output, 0.5
     recall for half, and counts an extra task as invented.
  3. Matching is case and punctuation insensitive and ignores a leading "[x] ".
  4. A fixture with no tasks scores invented tasks as a failure, not a pass.
  5. The report function prints a Markdown table row per model, and README gains
     a table where unmeasured cells say "not measured".
  6. Fixtures contain no personal data (test asserts no email or phone patterns).
- **Privacy note:** Synthetic data only; the scorer makes no network calls.

---

## Not in v1 (needs the owner or breaks the privacy line)

Cloud sync, accounts, crash reporting, analytics, ads, push or local reminders
for tasks (notification permission), Wi-Fi-only enforcement via connectivity
APIs (new permission), in-app update checks (network). Privacy-safe alternatives
are noted in `decision-log.md` (D-016).
