# Voice Notes: screen specs

Owner: ux-designer. Date: 2026-12-05. Tokens, roles and components are in
`design-system.md`; checks are in `accessibility.md`; visuals are in
`mockups/index.html`. Feature numbers refer to the Build order in
`docs/product/prd-v1.md`. All copy is English; sample names are harmless.

Conventions for every screen:

- Colors only from `ColorScheme` roles. Gutter 16 dp. Content max width 640 dp.
- Every icon button has a tooltip; every tappable target is at least 48x48 dp.
- Keys named here (`empty-notes`, `empty-search`, ...) are for widget tests.
- States listed per screen: default, loading, empty, error, long text, RTL,
  large text (200%).
- RTL: text widgets use `TextAlign.start` and inherit direction from content;
  a note that contains Urdu is rendered start-aligned right-to-left per
  paragraph. Layout chrome stays left-to-right (app is English).

Screen index

1. First run: welcome, model choice, download progress, microphone (feature 3)
2. Notes list, search, empty states (feature 1)
3. Recording state (hero)
4. Note screen: title, transcript with editing, summary, tasks (features 1, 4, 5)
5. Share or copy sheet
6. Delete confirmation
7. Settings (feature 2)
8. Storage and model management (feature 7)
9. Backup (export and import) (existing, restyled)
10. Benchmarks (existing, restyled)
11. Error, offline and permission states (feature 6)

---

## 1. First run (feature 3)

Shown once, full screen, no app bar, no back arrow on step 1. A 4-step flow with
a step indicator ("Step 2 of 4" as text plus four small dots; text is the
accessible label). Shown when the settings flag `firstRunDone` is absent.

### 1.1 Welcome

- Top: the app mark (cream mic over three lines on a 72 dp teal rounded square,
  radius 20; draw with an `Icon` and containers, no image asset needed).
- Headline `headlineSmall`: "Notes you speak, kept on your phone".
- Three lines, each with a leading icon in `primary` (24 dp), `bodyLarge`:
  1. `smartphone` "Recording, transcription and summaries all happen on this
     device."
  2. `lock_outline` "No account, no ads, no tracking. No note content leaves
     your phone."
  3. `cloud_download_outlined` "One download: speech and summary models, from
     huggingface.co. You choose when."
- Bottom pinned: `FilledButton` "Continue" (full width, 56 high).
- Text button under it: "How this works" is not shown (keep it short).
- Large text: the screen scrolls; the button stays pinned inside `SafeArea` and
  is never covered.

### 1.2 Model choice

- Headline: "Choose summary quality". Body: "The speech model (about 78 MB)
  is always downloaded. The summary model is the larger one."
- Two selectable cards (`RadioListTile` inside a `Card`, 72+ dp, whole card is
  the target, selected = `primaryContainer` bg and 2 dp `primary` border):
  - **Better** (preselected): "Better summaries" / "About 1.1 GB. Slower, more
    accurate." Badge chip "Recommended" (`secondaryContainer`).
  - **Quick**: "Faster summaries" / "About 470 MB. Smaller and quicker, less
    detailed."
  Sizes come from the downloader constants (acceptance 2 of feature 3), formatted
  by one shared function; never hardcode text.
- Info row under the cards, `bodySmall`: "Downloads come from huggingface.co,
  which can see your IP address. No note content is ever sent." and the
  `OnDeviceCue`.
- Wi-Fi advice row with `wifi_off`-free neutral icon `info_outline`: "A large
  download. Use Wi-Fi if you can." (No connectivity API; text only.)
- Footer: `FilledButton` "Download and continue" (label includes total, for
  example "Download 1.2 GB", computed), `TextButton` "Skip, set up later".
  Skip goes to the notes list and starts nothing; the existing download dialog
  appears later when needed (D-004).
- No request is made before the user taps the filled button.

### 1.3 Download progress

- Headline: "Downloading models". A list of files, each a block:
  file name in plain words ("Speech model"), `bodySmall` "34 MB of 78 MB",
  `LinearProgressIndicator` (8 dp) with `Semantics(value: "43 percent")`.
- Overall line: "Do not close the app. You can leave this screen on."
  (honest: no background service; killing the app restarts the file; say so:
  "If the app closes, the current file starts over.")
- Actions: `OutlinedButton` "Cancel" (stops the stream, deletes `.part`).
  Confirm only if more than one file has finished? No: cancel is cheap, no
  confirm; it says "Cancelled. Nothing is stored." in a snackbar.
- Success: all bars full, then auto-advance after 600 ms (instant when reduced
  motion) to step 4.
- Error (network lost, server error, not enough space): the bar of the failing
  file turns `error`; below the list an `ErrorCard` (screen 11) with the
  message and `FilledButton` "Retry" plus `TextButton` "Continue without it".
  Retry restarts only the failed file.
- Large text: file blocks stack vertically, nothing is truncated.

### 1.4 Microphone

- Icon circle `mic`, headline "Allow the microphone", body "Voice Notes needs the
  microphone to record. Audio stays on this device." Then
  `FilledButton` "Allow microphone" (this triggers the system prompt, after the
  rationale, as required by acceptance 6) and `TextButton` "Not now".
- Granted or Not now: go to the notes list (empty state). If denied, the list
  works; recording later shows the permission state (screen 11).
- Permanently denied at this step: replace button with "Open settings".

---

## 2. Notes list (feature 1)

Replaces `NotesPage`. Single column, `surface` background.

Layout, top to bottom:

1. **App bar**: title "Voice Notes" (`titleLarge`), actions: Search is not an
   icon any more because the search field is in the body; actions are Settings
   (`settings_outlined`, tooltip "Settings"). Overflow is not needed after
   feature 2 (backup, benchmarks and models move under Settings). Before
   feature 2 lands, keep the existing menus in an overflow `more_vert` menu.
2. **Search field**: below the app bar, scrolls away with the list (pinned
   not required), filled stadium field, hint "Search notes", leading `search`,
   trailing `close` (tooltip "Clear search") only when non-empty. Replaces the
   `searchOpenProvider` toggle (dev may keep the provider and show the field
   always; `searchQueryProvider` stays the source).
3. **List**: note rows (design-system "List row") separated by 8 dp.
4. **Footer** (after the last row): `OnDeviceCue` "All notes stay on this
   device" centered, `bodySmall`, 16 dp above the bottom padding.
5. **FAB**: extended "Record".

Row content:

- Title: `noteTitle(...)`, 1 line, ellipsis.
- Date: `friendlyDate(...)`, `bodySmall`, on the same line as a trailing duration
  is not shown (not stored); date only.
- Preview: summary if present else transcript, 2 lines, `onSurfaceVariant`.
- Status line replaces the preview while a job runs: spinner 16 dp +
  "Transcribing on this device..." (`bodyMedium`, `primary` icon); on failure:
  `error_outline` + "Transcription failed. Tap to retry." in `error` color text
  (6.2:1 on surface, see accessibility).
- Trailing: play/stop `IconButton` (48 dp) when the note has audio.
- Tap opens the note. Long press opens the delete confirmation (screen 6).
  Also expose "Delete" via the semantics custom action (accessibility.md) since
  long press is not discoverable.

States:

- **Loading**: centered `CircularProgressIndicator`, with `Semantics(label:
  "Loading notes")`. Not shown if data arrives in under 200 ms (no flash).
- **Empty (no notes)**, key `empty-notes`: empty-state widget, `mic` icon,
  headline "No notes yet", body "Tap Record, say what is on your mind, and it
  turns into text on this phone.", `FilledButton` "Record". The FAB stays.
- **Empty search**, key `empty-search`: `search_off` icon, headline "No notes
  match", body `No results for "{query}"` (query truncated to 40 chars with
  ellipsis), `TextButton` "Clear search".
- **Error loading**: `ErrorCard` "Could not load your notes" plus "Your notes are
  not deleted." and Retry. No exception text.
- **Search active, results**: same rows; matched words are not highlighted in
  v1 (no span support from FTS; out of scope).
- **Long title**: ellipsis at 1 line (100-char title at 200% scale must not
  overflow, acceptance 3).
- **RTL**: Urdu titles are start-aligned (right). Date stays left-to-right
  digits. Row leading/trailing do not mirror (app locale is English).
- **Large text 200%**: preview stays 2 lines; row grows; FAB stays extended
  but label may wrap to the compact FAB (icon only) when
  `textScaler >= 1.5` with tooltip "Record".

Interaction: a new note appears at the top with a 200 ms fade (none under
reduced motion). Playing audio changes the row play icon to stop; only one row
plays at a time (existing behavior).

---

## 3. Recording state (the hero)

Triggered by the FAB. Existing behavior: the list stays, the FAB toggles Stop.
Spec: when recording starts, show a bottom panel (not a new route, so the list
and the back stack are untouched, and rotating mid-recording keeps working):

- A `Material` panel (`surfaceContainerHigh`, top radius 28, safe area) sliding
  up 300 ms, height wraps content, about 240 dp:
  - `labelMedium` "Recording on this device" with a 10 dp `error` dot that
    pulses (opacity 1.0 to 0.4, 1 s). Under reduced motion the dot is static.
  - Timer `displaySmall`, tabular figures, "0:07". Updated each second; the
    screen reader does not announce each tick; it announces "Recording started"
    once and "Recording stopped" on stop (use `SemanticsService.announce`).
  - Level meter: a row of 24 bars (4 dp wide, gap 4, heights 4 to 32) driven by
    amplitude if the recorder exposes it; if not available, a static row of low
    bars is shown. Decorative: `ExcludeSemantics`.
  - `FilledButton` "Stop" (error fill, `onError` text, stop icon, 56 high, full
    width) is the only primary control.
- The list FAB is hidden while the panel is up (the Stop button replaces it).
- On Stop: the panel slides down, the new note row appears at the top in the
  Transcribing state. Snackbar not needed.
- Screen wake: unchanged from current behavior (not specified here).
- Failures: permission denied or recorder failed show screen 11 states; the
  panel never opens in that case.
- Rotating: panel keeps timer and state; in landscape it becomes a bottom-left
  aligned card max width 480.
- Large text: timer scales but is capped at `textScaler` 1.5 for this one style
  (`MediaQuery.withClampedTextScaling(maxScaleFactor: 1.5)`), the Stop button
  grows without limit.

---

## 4. Note screen (features 1, 4, 5)

Replaces `NoteDetailPage`. Single scrolling column (`ListView`, padding 16 and
bottom 96), reading width max 640.

App bar: back; title is empty (the note title lives in the body); actions:
Share (`share`, tooltip "Share or copy note", disabled if no text), Delete
(`delete_outline`, "Delete note"), overflow `more_vert` with "Summary
quality" (the current model popup) until Settings owns it (feature 2).

Body, in order:

1. **Header**: title `headlineSmall` (up to 3 lines then ellipsis) with a
   trailing `edit_outlined` icon button "Rename note" (feature 4); date
   `bodySmall` `onSurfaceVariant` under it. A play bar below when audio exists:
   a `Card` row with a 48 dp play/stop button, a thin `LinearProgressIndicator`
   when playing is not available (not in the current code; show only play and
   "Recording" label), the label "Recording" and nothing else.
2. **Summary** card (first, because the summary is what people read first):
   - Heading row: "Summary" `titleSmall` + `OnDeviceCue` text "Summarized on
     this device" (right aligned, wraps below at large scale).
   - Body `bodyLarge`, `SelectableText`.
   - Stale banner when `_summaryStale`: inside the card on top, `tertiary
     Container`, `tertiaryContainer` text: "You changed the transcript. The
     summary and tasks were made from the old text." Actions `TextButton`
     "Keep as is", `FilledButton.tonal` "Summarize again". Confirmation text for
     "Summarize again" (feature 5): dialog "Summarize again?" / "This replaces
     the summary and clears ticked tasks." / Cancel, Summarize.
   - Running: `CircularProgressIndicator` 20 dp + "Summarizing on this
     device..." and the rest of the card dimmed 60 percent.
   - Empty: body `onSurfaceVariant` "No summary yet." and `FilledButton.tonal`
     "Summarize" when a transcript exists (existing button moves here).
   - Failed: `ErrorCard` "The summary did not finish. Your transcript is
     untouched." with Retry (label "Retry summary").
3. **Tasks** card (hidden when none): heading "Tasks" with a counter "1 of 3
   done" (`bodySmall`). Each task is a `CheckboxListTile`-style row: checkbox at
   the start, text `bodyLarge`, whole row is the hit target, min height 56.
   Ticking animates the strikethrough over 100 ms and updates the counter;
   done rows are strikethrough in `onSurfaceVariant`. Semantics: label "{task},
   done" or "not done"; the checkbox exposes `checked`. Long task text wraps,
   never truncates. Urdu tasks start-align.
4. **Transcript** card:
   - Heading row: "Transcript" and trailing `edit_outlined` "Edit transcript"
     (hidden while editing or transcribing).
   - Read mode: `SelectableText` `bodyLarge`, long press selects (system
     toolbar gives Copy). No truncation; the whole 50,000-character text is
     shown (a `ListView` child), so scrolling is the page scroll.
   - Transcribing: spinner + "Transcribing on this device..." and disabled edit.
   - No transcript: "No transcript yet." and `FilledButton.tonal` "Transcribe"
     (or "Retry" after failure with an `ErrorCard` "Transcription failed. Your
     recording is safe.").
   - Empty result: `ErrorCard` "No speech was found" with "Try again" and "Type
     it yourself" (the second enters edit mode with an empty field).
   - **Edit mode**: the card body becomes a multiline outlined `TextField`
     (min 5 lines, key `transcript-editor`), counter `bodySmall` shown only
     within 1,000 characters of the 50,000 limit ("49,200 of 50,000"), error
     text from `transcriptEditProblem`. Under it: `TextButton` "Cancel",
     `FilledButton` "Save" (disabled until changed). A discard dialog appears on
     back or Cancel when dirty (existing copy: "Discard your changes?" / "The
     edited transcript has not been saved." / "Keep editing", "Discard").
   - After Save: snackbar "Transcript saved" with Undo (existing).
5. Bottom spacer 96.

Rename dialog (feature 4): `AlertDialog` "Rename note", outlined field prefilled
with the stored title (empty if derived), `helperText` "Leave empty to use the
first words of the note", counter "n/100", error "Titles can be up to 100
characters", actions Cancel and Save (Save disabled when over length).

Other states:

- **Loading** (note not yet read): app bar only and a centered progress
  indicator after 200 ms.
- **Deleted elsewhere**: pop with a snackbar "This note was deleted".
- **Long text**: Summary and Transcript never clip; the page scrolls.
- **RTL/Urdu**: each `SelectableText` start-aligns by content; the editor uses
  `textDirection: null` (auto) and `textAlign: TextAlign.start`. Line height
  1.8 for Arabic-script text. An "Experimental" badge is shown next to the
  transcript heading when the note's language is Urdu, if that is known (not
  stored in v3; show only when the transcript contains Arabic-script
  characters).
- **Large text 200%**: heading rows wrap (trailing cue moves under the heading);
  buttons wrap to full width.

---

## 5. Share or copy sheet (existing, restyled)

Modal bottom sheet, drag handle, top radius 28.

- Title `titleLarge` "Share or copy this note"; body `bodyMedium` "Choose what
  to include. The title and date always are."
- `CheckboxListTile` rows (48+ dp) for Summary, Tasks, Transcript, shown only for
  sections with content; all checked by default. Row subtitle with the size
  (for example "142 characters") is not specified in v1.
- Bottom: two buttons side by side: `OutlinedButton` "Copy" (copy icon) and
  `FilledButton` "Share" (share icon), each at least 48 high. Disabled when
  nothing is checked, with helper text "Pick at least one section".
- Below: `bodySmall` `onSurfaceVariant` "Nothing leaves your phone until you pick
  an app in the share menu." with the `smartphone` icon.
- Copy: close sheet, snackbar "Copied". Share failure: snackbar "Could not open
  the share sheet" (existing).
- Done tasks appear as `- [x] item` in the shared text (feature 5).
- Large text: buttons stack vertically, Share on top.
- Keyboard not used; the sheet still pads by `viewInsets`.

---

## 6. Delete confirmation (existing, restyled)

`AlertDialog`, radius 28.

- Title "Delete this note?"
- Body: "The text and the recording are erased from this phone and cannot be
  recovered. A backup file you saved earlier is not changed, but importing it
  on this phone will not bring this note back."
- Actions: `TextButton` "Cancel" (default focus), `FilledButton` "Delete" in
  `error`/`onError`.
- After delete: snackbar "Note deleted" (no Undo: deletion really erases; do not
  fake an undo).
- Opened from: long press on a list row, Delete icon on the note screen
  (screen closes after deleting), and the semantics custom action.
- Barrier dismiss = Cancel.

---

## 7. Settings (feature 2)

Route from the notes list app bar. `ListView` of grouped sections with a group
heading (`titleSmall`, `primary`, padding 16/24/16/8) and no dividers inside a
group; 1 dp `outlineVariant` divider between groups.

Groups and rows:

1. **Appearance**: `SegmentedButton` with System, Light, Dark (3 segments, full
   width, each at least 48 high). Changes apply immediately.
2. **Summaries**: "Summary quality" with `SegmentedButton` Quick (0.5B, about 470
   MB) and Better (1.5B, about 1.1 GB), default Better; helper text "Used for new
   summaries. Notes you already summarized keep their text."
3. **Language**: "Transcription language" as a `ListTile` that opens a bottom
   sheet of `RadioListTile`: "Auto", "English", "Urdu (experimental)" with
   subtitle "Less accurate. English works best." and the Experimental badge.
4. **Storage** (feature 7): row "Storage and models" with a trailing summary
   "1.2 GB" and chevron, opens screen 8.
5. **Backup**: rows "Save backup to file", "Share backup", "Import backup"
   (existing flows; passphrase dialogs restyled per design system; subtitle
   "Encrypted with a passphrase only you know").
6. **Benchmarks**: row "Transcription benchmarks" with chevron (screen 10).
7. **About**: "Version" with the version string; line "Everything stays on this device. Nothing is collected."; "Privacy policy" row showing
   the policy address with an open-in-new icon (tap opens it in the browser, or
   copies the address if no browser can; shown only while `kPrivacyPolicyUrl` is
   set); "Open source licenses" opens `showLicensePage`.

Copy rule: PRD feature 2 acceptance 5 forbids the words account, sign-in,
analytics and cloud on the settings screen, while its About scope asks for "No
account, no analytics, no tracking". These conflict. Design decision (REVIEW in
LOG): the About line is "Everything stays on this device. Nothing is
collected." The longer promise lives on first run and in the store listing,
where the test does not apply.

States: loading (rows with the defaults while the settings stream resolves, no
spinner); corrupt value shows the default; large text: segmented buttons wrap
into a vertical `RadioListTile` list when `textScaler >= 1.5`.

---

## 8. Storage and model management (feature 7)

Route from Settings. App bar "Storage".

- Summary card at the top: total used (large `headlineSmall`, for example
  "1.3 GB"), under it "Models 1.2 GB, recordings 84 MB, notes 1,204". A stacked
  bar (`Row` of `Expanded` flex boxes: models `primary`, recordings `tertiary`,
  other `outline`; height 12, radius 6) with a text legend (no color-only).
- **Models** group: one row per model with name in words ("Speech model",
  "Summary: Better"), size, state ("Downloaded", "Not downloaded", "In use"),
  and trailing `TextButton` "Delete" or "Download". Delete opens a dialog
  "Delete Summary: Better?" / "This frees 1.1 GB. Your notes are not affected.
  You can download it again later." / Cancel, Delete (error styled). While a
  transcription or summary runs: the Delete button is disabled and the row says
  "In use. Try again when it finishes."
- Partial files: row "Unfinished download" with size and "Remove".
- **Recordings** group: row "Recordings" with total size and "{n} notes have
  audio"; per-note deletion lives on the note screen overflow: "Delete
  recording only" with dialog "Delete the recording?" / "The text stays. The
  audio is erased and cannot be recovered." (optional per PRD).
- Missing file: row shows "Missing" and offers "Download". Never crashes.
- Download uses the first-run progress layout in a full-screen route.
- Empty (nothing downloaded): the summary card says "0 B used by models" and the
  rows say "Not downloaded" with "Download".
- Large text: sizes wrap beneath names; buttons full width.

---

## 9. Backup (existing, restyled)

Entry rows live in Settings (screen 7). Flows keep their current logic.

- Export: dialog "Protect your backup" with a passphrase field and a second
  "Repeat passphrase" field (obscured, toggle `visibility` with tooltip "Show
  passphrase"), helper "Only you know this. It cannot be recovered. Write it
  down." Buttons Cancel, "Create backup" (disabled until both match and meet the
  existing minimum). On success: snackbar "Backup saved" or the system share
  sheet.
- Import: file picker, then "Enter passphrase" dialog with one field, then
  progress "Importing..." then a result card "Imported 12 notes, skipped 3 you
  already have." (merge semantics from `merge.dart`).
- Errors use `ErrorCard` text from screen 11: wrong passphrase ("That passphrase
  does not match this backup. Try again."), corrupted file, newer format ("This
  backup was made by a newer version of the app. Update the app to read it.").
- Copy honesty: "The file stays where you save it. Voice Notes does not upload
  it." Do not claim the backup is "safe in the cloud"; there is none.

---

## 10. Benchmarks (existing, restyled)

Route from Settings. App bar "Benchmarks".

- Intro `bodyMedium` `onSurfaceVariant`: "How fast this phone transcribes and
  summarizes. Real-time factor below 1.0 means faster than the recording."
  (the term is explained once).
- Rows in a `Card` list: title "{model}: {RTF}" (`titleMedium`, RTF as
  `0.42x`), subtitle "Transcribe: audio 12.3 s, took 5.1 s". Summary rows:
  "{model}: 8.2 s" / "Summarize: 640 characters in, 180 out".
  Numbers use tabular figures.
- Empty: empty-state with `speed` icon, "No runs yet", "Record a note and its
  timings appear here." (existing copy is "No runs yet. Record a note first.").
- Error: `ErrorCard` "Could not load the timings" with Retry.
- This screen shows measurements only; nothing on it is quoted as a promise.

---

## 11. Error, offline and permission states (feature 6)

One `ErrorCard` widget with `icon`, `title`, `message`, `primaryAction`,
`secondaryAction`. Placement is inline (in the card or screen that failed),
not a snackbar, when the user must act. Snackbars are only for brief
confirmations or passive notices. No stack traces, no file paths, no "Exception"
text, ever; unknown failures use the generic card.

| State | Where | Title | Message | Actions |
|---|---|---|---|---|
| Model download failed | download screen, summary dialog | "Download did not finish" | "Check your connection and try again. The file starts over." | Retry; "Continue without it" |
| Offline | same | "You are offline" | "Models download from huggingface.co. Connect to the internet, ideally Wi-Fi, and try again. Your notes still work." | Retry |
| Not enough storage | before download | "Not enough space" | "This needs about 1.1 GB free. Delete something or choose Quick (470 MB)." | "Choose Quick"; "Manage storage" |
| Mic permission denied | record attempt | "Microphone is off" | "Voice Notes cannot record without it. Audio never leaves this device." | "Allow microphone" |
| Mic permanently denied | record attempt | "Microphone is blocked" | "Turn it on in your phone's settings for Voice Notes." | "Open settings" (no recording starts) |
| Recording failed to start | list | "Could not start recording" | "Another app may be using the microphone. Try again." | Retry |
| Transcription failed | note screen, list row | "Transcription failed" | "Your recording is safe. Try again, or type the text yourself." | Retry; "Type it yourself" |
| Transcription empty | note screen | "No speech was found" | "The recording may be silent or too quiet." | "Try again"; "Type it yourself" |
| Summary failed | note screen | "The summary did not finish" | "Your transcript is untouched." | "Retry summary" |
| Database could not open | app start | "Could not open your notes" | "Nothing was deleted. Close the app and open it again. If it keeps happening, restore a backup file." | Retry |
| Backup wrong passphrase | import | "Passphrase does not match" | "Check it and try again." | "Try again" |
| Backup corrupted | import | "This backup file is damaged" | "It could not be read. Nothing was imported." | OK |
| Backup too new | import | "Backup is from a newer version" | "Update Voice Notes, then import it again." | OK |
| Share failed | share sheet | snackbar | "Could not open the share sheet" | - |
| Generic | anywhere | "Something went wrong" | "Please try again. Your notes are safe." | Retry |

Rules:

- Every card says what is safe ("Your recording is safe") when true.
- Retry never loops automatically.
- Offline copy never promises anything about speed or availability.
- The mic-permission card is shown in place when the FAB is tapped (as a bottom
  sheet) rather than only a snackbar, so it is actionable.
- No "Send report" button, ever (privacy line).
