# Voice Notes: accessibility

Owner: ux-designer. Date: 2026-12-05. Palette: `design-system.md` section 2.

## 1. How the numbers were computed

WCAG 2.x relative luminance and contrast ratio, from the exact hex values in
`design-system.md`, with a short python3 script (sRGB channel / 255, linearize
with the 0.03928 threshold, `L = 0.2126 R + 0.7152 G + 0.0722 B`,
`ratio = (L1 + 0.05) / (L2 + 0.05)`). Ratios are rounded to two decimals.
Targets: 4.5:1 for text under 18 pt (or under 14 pt bold), 3:1 for large text,
icons, control borders and focus indicators.

```python
def lum(h):
    r, g, b = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    f = lambda c: c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)
def ratio(a, b):
    la, lb = sorted((lum(a), lum(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)
```

Feature 1's unit test should compute the same ratios from the theme's
`ColorScheme` (acceptance 6) for the pairs marked below.

Icon check: cream `#FFF3E0` on teal `#0E5A5E` is 7.25:1 (the identity pair).

## 2. Light theme

| Foreground | Background | Ratio | Needed | Result |
|---|---|---|---|---|
| `onSurface` | `surface` | 16.24:1 | 4.5:1 | pass |
| `onSurface` | `surfaceContainerLowest` | 16.74:1 | 4.5:1 | pass |
| `onSurface` | `surfaceContainer` | 14.74:1 | 4.5:1 | pass |
| `onSurface` | `surfaceContainerHighest` | 13.18:1 | 4.5:1 | pass |
| `onSurfaceVariant` | `surface` | 9.02:1 | 4.5:1 | pass |
| `onSurfaceVariant` | `surfaceContainer` | 8.18:1 | 4.5:1 | pass |
| `onSurfaceVariant` | `surfaceContainerHighest` | 7.32:1 | 4.5:1 | pass |
| `primary` | `surface` | 7.54:1 | 4.5:1 | pass |
| `primary` | `surfaceContainer` | 6.84:1 | 4.5:1 | pass |
| `onPrimary` | `primary` | 7.25:1 | 4.5:1 | pass |
| `onPrimaryContainer` | `primaryContainer` | 12.06:1 | 4.5:1 | pass |
| `onSecondary` | `secondary` | 6.05:1 | 4.5:1 | pass |
| `onSecondaryContainer` | `secondaryContainer` | 12.55:1 | 4.5:1 | pass |
| `onTertiary` | `tertiary` | 6.44:1 | 4.5:1 | pass |
| `onTertiaryContainer` | `tertiaryContainer` | 13.28:1 | 4.5:1 | pass |
| `tertiary` | `surface` | 6.44:1 | 4.5:1 | pass |
| `error` | `surface` | 6.20:1 | 4.5:1 | pass |
| `onError` | `error` | 6.54:1 | 4.5:1 | pass |
| `onErrorContainer` | `errorContainer` | 12.77:1 | 4.5:1 | pass |
| `error` | `surfaceContainer` | 5.62:1 | 4.5:1 | pass |
| `outline` | `surface` | 4.73:1 | 3:1 | pass |
| `outline` | `surfaceContainer` | 4.29:1 | 3:1 | pass |
| `outlineVariant` | `surface` | 1.56:1 | 1:1 | pass |
| `primary` | `surfaceContainerHighest` | 6.11:1 | 4.5:1 | pass |
| `onInverseSurface` | `inverseSurface` | 11.52:1 | 4.5:1 | pass |
| `inversePrimary` | `inverseSurface` | 7.59:1 | 3:1 | pass |
| `secondary` | `surface` | 6.05:1 | 4.5:1 | pass |
| `primaryContainer` | `surface` | 1.22:1 | 3:1 | not required (see note) |

Notes:
- `outlineVariant` vs `surface` (1.56:1) is a decorative hairline divider and
  card border, never the only cue for an interactive control, so no ratio is
  required. Form fields use `outline` (4.73:1 on `surface`, 4.29:1 on
  `surfaceContainer`).
- `primaryContainer` vs `surface` is 1.22:1. It is a fill that always contains
  text or an icon from `onPrimaryContainer` (12.06:1) and a label, so the fill
  edge is not relied on. Selected cards additionally get a 2 dp `primary`
  border (7.54:1 on `surface`).
- Disabled controls are exempt from contrast rules; for reference
  `onSurface` at 38% on `surface` is 2.34:1, so disabled state is also
  conveyed by shape and by the control's own label where it matters (for
  example helper text "Pick at least one section").

## 3. Dark theme

| Foreground | Background | Ratio | Needed | Result |
|---|---|---|---|---|
| `onSurface` | `surface` | 14.17:1 | 4.5:1 | pass |
| `onSurface` | `surfaceContainerLowest` | 14.76:1 | 4.5:1 | pass |
| `onSurface` | `surfaceContainer` | 12.56:1 | 4.5:1 | pass |
| `onSurface` | `surfaceContainerHighest` | 9.58:1 | 4.5:1 | pass |
| `onSurfaceVariant` | `surface` | 9.77:1 | 4.5:1 | pass |
| `onSurfaceVariant` | `surfaceContainer` | 8.66:1 | 4.5:1 | pass |
| `onSurfaceVariant` | `surfaceContainerHighest` | 6.61:1 | 4.5:1 | pass |
| `primary` | `surface` | 10.32:1 | 4.5:1 | pass |
| `primary` | `surfaceContainer` | 9.15:1 | 4.5:1 | pass |
| `onPrimary` | `primary` | 7.37:1 | 4.5:1 | pass |
| `onPrimaryContainer` | `primaryContainer` | 6.62:1 | 4.5:1 | pass |
| `onSecondary` | `secondary` | 7.72:1 | 4.5:1 | pass |
| `onSecondaryContainer` | `secondaryContainer` | 7.28:1 | 4.5:1 | pass |
| `onTertiary` | `tertiary` | 7.60:1 | 4.5:1 | pass |
| `onTertiaryContainer` | `tertiaryContainer` | 7.29:1 | 4.5:1 | pass |
| `tertiary` | `surface` | 10.57:1 | 4.5:1 | pass |
| `error` | `surface` | 10.72:1 | 4.5:1 | pass |
| `onError` | `error` | 7.66:1 | 4.5:1 | pass |
| `onErrorContainer` | `errorContainer` | 7.17:1 | 4.5:1 | pass |
| `error` | `surfaceContainer` | 9.50:1 | 4.5:1 | pass |
| `outline` | `surface` | 5.65:1 | 3:1 | pass |
| `outline` | `surfaceContainer` | 5.01:1 | 3:1 | pass |
| `outlineVariant` | `surface` | 1.94:1 | 1:1 | pass |
| `primary` | `surfaceContainerHighest` | 6.98:1 | 4.5:1 | pass |
| `onInverseSurface` | `inverseSurface` | 11.13:1 | 4.5:1 | pass |
| `inversePrimary` | `inverseSurface` | 6.15:1 | 3:1 | pass |
| `secondary` | `surface` | 10.59:1 | 4.5:1 | pass |
| `primaryContainer` | `surface` | 2.30:1 | 3:1 | not required (see note) |

Notes:
- `primaryContainer` vs `surface` (2.30:1) is a fill that contains
  `onPrimaryContainer` text at 6.62:1. Same rule as light.
- Do not place `primary` (`#85CFD1`) text or icons on `primaryContainer`
  (`#0E5A5E`): 4.48:1, just under 4.5. Do not place `onSurfaceVariant` text on
  `primaryContainer` either (4.24:1). Use `onPrimaryContainer`.
- Selected card in dark: `primaryContainer` fill + 2 dp `primary` border
  (10.32:1 on `surface`).

## 4. Touch targets

- Minimum 48 x 48 dp for every tappable element (`AppSpace.minTarget`).
  Icon buttons use the default 48 dp `IconButton`; chips set
  `materialTapTargetSize: MaterialTapTargetSize.padded`; checkboxes live inside
  a full-row `CheckboxListTile` (row min height 56).
- At least 8 dp between adjacent targets (the Copy and Share buttons use a 12 dp
  gap; row actions sit in separate columns).
- The whole list row is the target for opening a note; the play button is a
  separate 48 dp target on its right.
- The recording Stop button is 56 dp high and full width, in the thumb zone at
  the bottom.
- Test: a widget test checks `tester.getSize(find.byType(IconButton))` is at
  least 48 in both dimensions for each screen.

## 5. Text scaling up to 200%

- All text uses `sp` (Flutter default `TextScaler`); no `textScaleFactor`
  overrides except the recording timer, capped at 1.5 so it fits (the Stop
  button and labels still scale fully).
- No fixed heights on text containers; use `constraints: BoxConstraints(minHeight:)`.
- Rows grow; title stays 1 line with ellipsis, preview 2 lines, so a row at 200%
  is at most about 3x taller, and the full title is exposed through semantics.
- Rows of two or more buttons use `Wrap` (or stack) when
  `MediaQuery.textScalerOf(context).scale(14) >= 24` (about 170%).
- FAB: when scale is 1.5 or more it collapses to the icon-only FAB with the
  tooltip "Record"; the empty-state "Record" button remains.
- Segmented controls (Settings) turn into `RadioListTile` lists at 1.5 or more.
- Verify: widget tests at `textScaler: TextScaler.linear(2.0)` for list row (100
  character title), note screen, first-run model choice and settings; assert no
  `FlutterError` overflow.

## 6. Screen reader (TalkBack) labels

Every icon-only control has a `tooltip` (which TalkBack reads). Labels:

| Control | Label |
|---|---|
| Record FAB idle / recording | "Record" / "Stop recording" |
| Search field | "Search notes"; clear button "Clear search" |
| Settings | "Settings" |
| Play / stop on row | "Play recording of {title}" / "Stop playing {title}" |
| Share, Delete | "Share or copy note", "Delete note" |
| Edit transcript, Rename | "Edit transcript", "Rename note" |
| Task checkbox | "{task}", checked state exposed as value "done" or "not done" |
| Task counter | "1 of 3 tasks done" |
| Progress bar | "{file name}, {percent} percent downloaded" via `Semantics(value:)` |
| Step indicator | "Step 2 of 4" |
| Recording timer | announced once at start and stop only ("Recording started", "Recording stopped, 7 seconds") via `SemanticsService.announce`; ticking text is `excludeSemantics` or `liveRegion: false` |
| Level meter, decorative icons, `OnDeviceCue` icon | excluded from semantics |
| Note row | merged semantics: "{title}, {date}, {preview}" plus custom actions "Delete note" and "Play recording"; long press is not required to reach delete |
| Error card | `Semantics(liveRegion: true)` so a new error is read when it appears |
| Dialogs | title is read on open; destructive button label includes the object ("Delete note") |

Order: reading order follows visual order (header, summary, tasks, transcript).
Group the row title/date/preview into one focus stop with `MergeSemantics`.
Headings (section titles) use `Semantics(header: true)`.

## 7. RTL and Urdu text

- The app chrome is English and stays left-to-right (no localization in v1).
- Transcript, summary, task and title text use `TextAlign.start` and no forced
  `TextDirection`; Flutter infers direction per paragraph from the first strong
  character, so Urdu lines start on the right. In the editor, leave
  `textDirection` null.
- Mixed text (an English word in Urdu) relies on the bidi algorithm; do not
  concatenate with directional punctuation; wrap numbers and dates in their own
  `Text`.
- Arabic-script line height 1.8 on `bodyLarge` (glyphs have tall ascenders).
- The list row's title/preview are start-aligned per row; the play button stays
  at the physical right (layout is LTR) so muscle memory is stable.
- Urdu is experimental (D-001): the "Experimental" badge and honest copy
  ("Less accurate. English works best.") are required wherever Urdu is offered.
- Verify with a widget test that pumps an Urdu title and checks the rendered
  paragraph direction (`RenderParagraph.textDirection == TextDirection.rtl`).
  Whether the owner's phone has an Urdu-capable font is unverified.

## 8. Reduced motion and other settings

- Read `MediaQuery.disableAnimationsOf(context)` (Android "Remove animations").
  When true: durations become `Duration.zero` for page, sheet, panel, fade and
  strikethrough animations; the pulsing record dot is static; the level meter
  is a static row; progress bars still move (they convey data) but without easing.
- No flashing content; no animation longer than 300 ms.
- Motion never carries information alone: recording state also shows text
  "Recording" and the timer.
- Color is never the only cue: errors have icon and text; done tasks have
  strikethrough and checkbox; selected cards have a border and a radio.
- Keyboard and switch access: focus order follows reading order; focus ring is
  the M3 default `primary` 2 dp (7.54:1 light, 10.32:1 dark on `surface`, above
  the 3:1 requirement).
- Bold text, high contrast and font size system settings: honored because all
  sizes are text-scaled and colors come from the scheme.
- Haptics: a short selection click on start and stop of recording only.
- Timeouts: no time-limited UI. Snackbars last 4 s; actions that matter (errors)
  live in cards, not snackbars.

## 9. Test checklist for developers

1. Contrast unit test for the pairs in sections 2 and 3 marked 4.5 or 3.
2. Tooltip or `Semantics` label on every `IconButton` (feature 1 acceptance 5).
3. 200% scale: no overflow on list row, note screen, first run, settings.
4. Target size test (48 dp).
5. Reduced-motion test: with `disableAnimations: true`, `pumpAndSettle` finishes
   without pending timers from pulsing animations.
6. RTL paragraph direction test.
7. Manual (manager, on the phone): TalkBack walk-through of first run, record,
   open note, tick a task, delete. Not done overnight, unverified.
