# UI review from rendered screenshots

Reviewer: ux-designer + qa-engineer + flutter-developer (one pass), 2026-12-05.
Method: `SCREENSHOTS=1 flutter test --timeout 120s test/tools/ui_screenshots_test.dart`
renders the real widgets with the real `AppTheme` to `docs/design/actual/*.png`
(390x844 at pixel ratio 2; 360x640 for `-small`; text scale 2.0 for `-large`).
Every image was opened and looked at. Compared with `docs/design/design-system.md`,
`screens.md`, `accessibility.md`.

Harness limits (so none of these are listed as app defects):
- Fonts: Roboto and Material Icons are the real SDK files. Urdu uses
  `NotoNastaliq.ttc` from this Mac, so Urdu shapes are real but the typeface is
  not what a phone will pick (unverified on Android; the phone may use another
  Noto face).
- No status bar, safe areas, system back arrow (the screen under test is the app
  home) or keyboard. The recording timer reads 0:00 because it uses a real clock.
- Shadows are enabled (flutter_test draws them as black outlines by default).
- Not a phone: touch feel, scrolling, animation, TalkBack are not covered.

Severity: High = spec violation or user-visible breakage; Medium = clear polish or
legibility problem; Low = small or subjective.

## Fixed in this pass

| # | Screen | Defect seen | Sev | Fix | Check |
|---|---|---|---|---|---|
| F1 | Delete dialog | The destructive "Delete" button was teal (primary), same as a safe action. Design system section 6 says destructive confirms use `error`/`onError`. | High | Red/`onError` fill in `delete_note.dart` | `delete-dialog-*`: before teal pill, after red pill (light) and pink `error` pill (dark) |
| F2 | Rename dialog | Helper text "Leave empty to use the first words of the note" was cut off with an ellipsis at 1.0 scale ("...of the...") and at 2.0 ("...the fi..."). | Medium | `helperMaxLines: 4` | `rename-dialog-light`, `-light-large`: full sentence now shown |
| F3 | Error cards (summary, transcription, first-run download) | Action buttons ("Retry", "Continue without it") were indented about 12 dp from the message text above, so the card looked misaligned. | Low | Button style: start-align, no start padding (48 dp target kept) in `error_card.dart` | `note-transcription-error-light`: "Retry" now lines up with the message |
| F4 | Note screen, Urdu tasks | Checkbox stayed at the far left while the right-to-left task text sat at the far right, with a ~200 dp gap. | Medium | Each task row takes the text's direction, so the checkbox sits next to the text (`note_detail_page.dart`) | `note-urdu-light`: checkbox now at the right beside the text |
| F5 | Notes list | A note whose title is derived from its summary showed the same text twice ("Lunch plan" then "Lunch plan."). | Low | Preview hidden when it only repeats the title (`notes_page.dart`) | `notes-populated-light`: "Lunch plan" row has no duplicate line; test added |
| F6 | Note screen, no summary | The "Summarized on this device" cue showed next to "No summary yet." That claims something that did not happen. | Medium | Cue shown only when a summary exists or is running | `note-transcription-error-light`: heading is plain "Summary"; test added |

All six are widget styling and layout only: no behavior, data, schema or wording
of privacy text changed.

## What is good

- Palette: teal on cream and the teal-black dark theme match the spec and the icon;
  light and dark are clearly one brand. No unreadable pair seen in 61 images.
- First run: four steps with clear hierarchy, one primary button per step, the
  Recommended chip and radio cards read well, the failure card is calm and says
  what to do.
- Note screen: summary, tasks, transcript are clearly separated; struck-through
  done tasks keep readable contrast; the stale-summary banner (amber) is visibly
  "attention, not error" in both themes; error cards are readable.
- Text at 2.0 scale: settings switches from segmented buttons to radio rows, the
  FAB turns into an icon, the share sheet, dialogs and first-run all stay inside
  the screen. No overflow stripes or clipped buttons in any image.
- Recording panel: one large timer and one big red Stop; "on this device" cue.
- Urdu: titles, previews, summary and transcript are right-aligned with generous
  line height and no boxes, and the Experimental badge shows.

## Per screen

### First run (`first-run-1..4`)
Good: privacy lines with icons, step dots, bottom-pinned primary action,
download progress with MB text, error card.
- Low: at 2.0 scale on step 2 the heading uses 3 lines and the two model cards
  scroll under the pinned buttons, so only one card is visible before scrolling
  (`first-run-2-choice-light-large`). Acceptable because it scrolls; not changed.
- Low: on the failure screen the outlined "Cancel" stays at the bottom next to
  "Retry" and "Continue without it" in the card. Three ways out; REVIEW (copy and
  flow, not changed).
- Low: the microphone step (`first-run-4-microphone-*`) has a large empty middle
  (content top, buttons bottom). Normal for this layout.

### Notes list (`notes-*`)
Good: search pill, cards with title/date/preview, transcribing row (spinner in
teal), failed row (red icon and text), Urdu row, footer cue, empty and
no-results states, recording panel.
- Low: empty state has a "Record" button and the FAB "Record" at once
  (`notes-empty-light`). Redundant but covered by a test; REVIEW.
- Low: failed row says "Tap to retry" but tapping opens the note, where the Retry
  button is. REVIEW (copy).
- Low: the Urdu row's date stays left-aligned under a right-aligned title
  (`notes-populated-light`). Mixed directions in one card; not changed.
- Low: at 2.0 scale titles and previews clip to 1 and 2 lines
  ("A to-do list for tomo..."). This is what the existing test and spec require
  (`long title is one line with an ellipsis`); REVIEW whether two title lines at
  large text would be better.
- Low: the recording panel shows a static row of 22 gray dots that looks like a
  waveform placeholder (`notes-recording-light`). REVIEW: remove or animate.
- Low: at 2.0 scale the search icon stays 24 dp next to very large hint text.

### Note screen (`note-*`)
Good: see above.
- Low: the derived title (first sentence of the summary) is shown big and then
  repeated by the summary right below (`note-full-light`). Same cause as F5; the
  title is user-visible by design, not changed.
- Low: at 2.0 scale the headline takes 3 lines of ~48 sp and about a third of the
  screen (`note-full-light-large`). Matches "scales to 200%"; REVIEW.
- Low: the Urdu title is right-aligned inside its slot, which ends short of the
  card edge because of the pencil button (`note-urdu-light`).
- Low (stale banner): the tonal teal "Summarize again" button on the amber banner
  is a slightly odd color pairing (`note-stale-summary-light`); readable.
- Editing (`note-editing-*`): field, Cancel and Save fine. The first render showed
  a faded Save; that was the harness capturing mid-transition (fixed in the
  harness by waiting 400 ms), not an app defect.

### Settings (`settings-*`, tall surface)
Good: grouped headings in teal, segmented controls, readable captions.
- Low: "Speech model" shows the raw name "tiny" in lowercase.
- Low: "Privacy policy" shows the placeholder "[PUBLIC URL]" (known, by design
  until a URL exists).
- Low: "Save backup to file" and "Share backup" repeat the same caption.

### Share sheet, rename and delete dialogs
Good after fixes: sheet with checkboxes and Copy/Share, dialogs with rounded
corners and clear actions in both themes and at 2.0 scale.
- Low: checkbox column in the share sheet ends 11 dp short of the buttons' right
  edge (`share-sheet-light`).

### Benchmarks (`benchmarks-*`)
- Low: plain list with no cards, and "RTF" is not explained
  (`benchmarks-light`). A developer-facing screen; not changed.

## Not verified
- Urdu on a real Android font; real device rendering; system back button, status
  bar and safe areas; animations; the live recording timer; TalkBack; landscape
  and tablets; the iOS look (the simulator cannot link, see LOG).
