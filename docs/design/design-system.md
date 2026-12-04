# Voice Notes: design system

Owner: ux-designer. Date: 2026-12-05. Inputs: `docs/product/prd-v1.md`
(feature 1, AppTheme), the app icon (`tools/make_icons.py`: cream microphone
over three text lines on deep teal `#0E5A5E`, cream `#FFF3E0`), the current
screens in `lib/features/*/ui/`. Manager decision: teal and cream identity
(settles D-010's open theme question).

Everything here is buildable with standard Flutter Material 3 widgets and no new
dependency. Fonts are the platform system font (Roboto on Android); nothing is
fetched at runtime.

## 1. Identity in one paragraph

Calm, fast, trustworthy. A quiet cream page with deep teal as the single strong
voice, and a warm amber used only for attention. The recording moment is the
hero: the Record button is the largest, most colorful thing on the notes list,
and while recording the screen turns to one large timer and one Stop button.
Privacy is shown as a feature through a small "On this device" cue (section 9).

REVIEW: palette choices below (teal primary, amber tertiary, cream surfaces,
teal-black dark surfaces) are subjective. They are all defined in one file
(`AppTheme`), so changing the seed is one edit.

## 2. Color

Seed color: `Color(0xFF0E5A5E)` (the icon background). We do not call
`ColorScheme.fromSeed` for the final values; we pass the two hand-tuned schemes
below as `ColorScheme(...)` so the app matches the icon exactly and the contrast
numbers in `accessibility.md` stay true. (Dev may keep `fromSeed` only for
dynamic/other roles that are not listed; none are needed.)

Design rules:

- Light surfaces are warm cream (`#FFF8EE` page), a lighter step than the icon
  cream `#FFF3E0` so text cards read as paper. `#FFF3E0` itself is used as
  `onPrimary` (text on teal), exactly as in the icon.
- Dark surfaces are a teal-tinted near-black (`#101615`), not pure black and not
  neutral gray, so dark mode is clearly the same brand. Text is warm cream-gray.
- `primary` = teal. `tertiary` = amber, used for "needs attention, not an error"
  (stale summary, low storage, experimental language badge).
- `error` is red and is used for failures and destructive confirms only.
- The recording state uses `error` fill on the Record button (red means "live").
- Never put `primary` text on `primaryContainer` in dark mode (4.48:1, just
  under 4.5). Use `onPrimaryContainer` there.

### 2.1 Roles

| Role | Light | Dark |
|---|---|---|
| `primary` | `#0E5A5E` | `#85CFD1` |
| `onPrimary` | `#FFF3E0` | `#00373A` |
| `primaryContainer` | `#CFE8E5` | `#0E5A5E` |
| `onPrimaryContainer` | `#00292C` | `#CFF1F1` |
| `secondary` | `#456562` | `#A9CCC8` |
| `onSecondary` | `#FFF8EE` | `#0F3532` |
| `secondaryContainer` | `#D9E6DF` | `#2B4B48` |
| `onSecondaryContainer` | `#0A2523` | `#C5E8E4` |
| `tertiary` | `#8A4B0F` | `#F2BA83` |
| `onTertiary` | `#FFF8EE` | `#4A2800` |
| `tertiaryContainer` | `#FFDCB8` | `#6A3A05` |
| `onTertiaryContainer` | `#2D1500` | `#FFDCB8` |
| `error` | `#B3261E` | `#F2B8B5` |
| `onError` | `#FFFFFF` | `#601410` |
| `errorContainer` | `#F9DEDC` | `#8C1D18` |
| `onErrorContainer` | `#410E0B` | `#F9DEDC` |
| `surface` | `#FFF8EE` | `#101615` |
| `onSurface` | `#1F1B15` | `#E8E2D4` |
| `onSurfaceVariant` | `#4B4538` | `#C3BDAE` |
| `surfaceContainerLowest` | `#FFFCF7` | `#0B1110` |
| `surfaceContainerLow` | `#FBF2E3` | `#161D1C` |
| `surfaceContainer` | `#F6EDDC` | `#1A2221` |
| `surfaceContainerHigh` | `#F0E7D5` | `#242C2B` |
| `surfaceContainerHighest` | `#EAE1CE` | `#2E3636` |
| `outline` | `#766F5F` | `#8D9089` |
| `outlineVariant` | `#D1C9B5` | `#3F4845` |
| `inverseSurface` | `#33302A` | `#E8E2D4` |
| `onInverseSurface` | `#F7EFE2` | `#2B2A25` |
| `inversePrimary` | `#8FD0D2` | `#0E5A5E` |
| `scrim` | `#000000` | `#000000` |
| `shadow` | `#000000` | `#000000` |
| `surfaceTint` | `#0E5A5E` | `#85CFD1` |

### 2.2 Flutter-ready `ColorScheme`

Put these in `lib/core/theme/app_theme.dart`. `shadow` and `scrim` are black.

```dart
const ColorScheme lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF0E5A5E),
  onPrimary: Color(0xFFFFF3E0),
  primaryContainer: Color(0xFFCFE8E5),
  onPrimaryContainer: Color(0xFF00292C),
  secondary: Color(0xFF456562),
  onSecondary: Color(0xFFFFF8EE),
  secondaryContainer: Color(0xFFD9E6DF),
  onSecondaryContainer: Color(0xFF0A2523),
  tertiary: Color(0xFF8A4B0F),
  onTertiary: Color(0xFFFFF8EE),
  tertiaryContainer: Color(0xFFFFDCB8),
  onTertiaryContainer: Color(0xFF2D1500),
  error: Color(0xFFB3261E),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFF9DEDC),
  onErrorContainer: Color(0xFF410E0B),
  surface: Color(0xFFFFF8EE),
  onSurface: Color(0xFF1F1B15),
  onSurfaceVariant: Color(0xFF4B4538),
  surfaceContainerLowest: Color(0xFFFFFCF7),
  surfaceContainerLow: Color(0xFFFBF2E3),
  surfaceContainer: Color(0xFFF6EDDC),
  surfaceContainerHigh: Color(0xFFF0E7D5),
  surfaceContainerHighest: Color(0xFFEAE1CE),
  outline: Color(0xFF766F5F),
  outlineVariant: Color(0xFFD1C9B5),
  inverseSurface: Color(0xFF33302A),
  onInverseSurface: Color(0xFFF7EFE2),
  inversePrimary: Color(0xFF8FD0D2),
  scrim: Color(0xFF000000),
  shadow: Color(0xFF000000),
  surfaceTint: Color(0xFF0E5A5E),
);

const ColorScheme darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFF85CFD1),
  onPrimary: Color(0xFF00373A),
  primaryContainer: Color(0xFF0E5A5E),
  onPrimaryContainer: Color(0xFFCFF1F1),
  secondary: Color(0xFFA9CCC8),
  onSecondary: Color(0xFF0F3532),
  secondaryContainer: Color(0xFF2B4B48),
  onSecondaryContainer: Color(0xFFC5E8E4),
  tertiary: Color(0xFFF2BA83),
  onTertiary: Color(0xFF4A2800),
  tertiaryContainer: Color(0xFF6A3A05),
  onTertiaryContainer: Color(0xFFFFDCB8),
  error: Color(0xFFF2B8B5),
  onError: Color(0xFF601410),
  errorContainer: Color(0xFF8C1D18),
  onErrorContainer: Color(0xFFF9DEDC),
  surface: Color(0xFF101615),
  onSurface: Color(0xFFE8E2D4),
  onSurfaceVariant: Color(0xFFC3BDAE),
  surfaceContainerLowest: Color(0xFF0B1110),
  surfaceContainerLow: Color(0xFF161D1C),
  surfaceContainer: Color(0xFF1A2221),
  surfaceContainerHigh: Color(0xFF242C2B),
  surfaceContainerHighest: Color(0xFF2E3636),
  outline: Color(0xFF8D9089),
  outlineVariant: Color(0xFF3F4845),
  inverseSurface: Color(0xFFE8E2D4),
  onInverseSurface: Color(0xFF2B2A25),
  inversePrimary: Color(0xFF0E5A5E),
  scrim: Color(0xFF000000),
  shadow: Color(0xFF000000),
  surfaceTint: Color(0xFF85CFD1),
);
```

Contrast of every text and control pairing is in `accessibility.md`
(computed with a python3 script, not estimated).

### 2.3 Semantic helpers (not in `ColorScheme`)

Add as a `ThemeExtension<AppColors>` or as const fields on `AppTheme`; both
brightnesses use roles that already pass contrast.

| Use | Light | Dark | Notes |
|---|---|---|---|
| Recording live (button fill, dot) | `error` `#B3261E` | `error` `#F2B8B5` | text on it uses `onError` |
| "Done" task text | `onSurfaceVariant` + strikethrough | same | strikethrough and checkbox carry the state, not color alone |
| "On this device" cue | `onSurfaceVariant` text, `primary` icon | same | see section 9 |
| Experimental badge | `tertiaryContainer` / `onTertiaryContainer` | same | used for Urdu |
| Stale-summary banner | `tertiaryContainer` / `onTertiaryContainer` | same | not an error |
| Error card | `errorContainer` / `onErrorContainer` | same | |

## 3. Typography

System font, Material 3 type scale, with these tweaks. The note body is the
product, so it gets a generous line height and a slightly larger size than the
M3 default.

| Style | Size / line height | Weight | Use |
|---|---|---|---|
| `displaySmall` (recording timer) | 48 / 56 | 300, tabular figures | record screen |
| `headlineSmall` | 24 / 32 | 600 | note title on note screen |
| `titleLarge` | 22 / 28 | 600 | app bar title, dialog titles via `titleLarge` |
| `titleMedium` | 16 / 24, +0.1 | 600 | list row title, section headings |
| `titleSmall` | 14 / 20, +0.1 | 600 | small headings |
| `bodyLarge` | 17 / 26 | 400 | transcript and summary body |
| `bodyMedium` | 15 / 22 | 400 | previews, descriptions |
| `bodySmall` | 13 / 18 | 400 | dates, captions (never below 12 sp) |
| `labelLarge` | 14 / 20, +0.1 | 600 | buttons |
| `labelMedium` | 12 / 16, +0.5 | 600 | chips, badges |

Rules:

- Weight 600 is `FontWeight.w600`. Do not use bold (700) in body text.
- The timer and any durations/sizes use `FontFeature.tabularFigures()` so digits
  do not jitter.
- Colors: titles `onSurface`; secondary lines `onSurfaceVariant`.
- Text scales with the system up to 200% (see `accessibility.md`). Never set
  fixed heights on text containers; use `minHeight`.
- Transcript and summary are `SelectableText` with `textAlign: TextAlign.start`
  and no forced `TextDirection`, so Urdu (RTL) lines align correctly.
- Urdu fallback: Roboto has no Arabic-script glyphs; Android falls back to Noto
  Naskh/Nastaliq if installed (unverified on the owner's phone; spec this as
  experimental). Give Urdu text 1.1x the line height (`height: 1.8` on
  `bodyLarge`) via `Directionality`-aware helper `isRtlText(String)`.

```dart
TextTheme appTextTheme(TextTheme base) => base.copyWith(
  displaySmall: base.displaySmall!.copyWith(
    fontSize: 48, height: 56 / 48, fontWeight: FontWeight.w300,
    fontFeatures: const [FontFeature.tabularFigures()]),
  headlineSmall: base.headlineSmall!.copyWith(
    fontSize: 24, height: 32 / 24, fontWeight: FontWeight.w600),
  titleLarge: base.titleLarge!.copyWith(
    fontSize: 22, height: 28 / 22, fontWeight: FontWeight.w600),
  titleMedium: base.titleMedium!.copyWith(
    fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w600, letterSpacing: 0.1),
  titleSmall: base.titleSmall!.copyWith(
    fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w600, letterSpacing: 0.1),
  bodyLarge: base.bodyLarge!.copyWith(fontSize: 17, height: 26 / 17),
  bodyMedium: base.bodyMedium!.copyWith(fontSize: 15, height: 22 / 15),
  bodySmall: base.bodySmall!.copyWith(fontSize: 13, height: 18 / 13),
  labelLarge: base.labelLarge!.copyWith(
    fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w600, letterSpacing: 0.1),
  labelMedium: base.labelMedium!.copyWith(
    fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w600, letterSpacing: 0.5),
);
```

REVIEW: system font rather than a bundled font. A bundled font would add size
and a license check; the privacy and size rules favor none. Revisit only if the
owner wants more personality.

## 4. Spacing, radius, elevation, motion constants

```dart
abstract final class AppSpace {
  static const double xxs = 4, xs = 8, sm = 12, md = 16, lg = 24, xl = 32, xxl = 48;
  static const double pageGutter = 16;       // horizontal page padding
  static const double minTarget = 48;        // minimum touch target
  static const double maxReadingWidth = 640; // center content on wide screens
}
abstract final class AppRadius {
  static const double chip = 8, field = 12, card = 16, sheet = 28, dialog = 28;
  // buttons and FAB use StadiumBorder / M3 defaults
}
abstract final class AppMotion {
  static const fast = Duration(milliseconds: 100);   // state change, checkbox
  static const base = Duration(milliseconds: 200);   // fades, expand
  static const slow = Duration(milliseconds: 300);   // page, sheet
  static const curve = Curves.easeOutCubic;
  static const curveIn = Curves.easeInCubic;
}
```

Elevation: tonal, not shadow. Use `surfaceContainer*` roles for layering and
elevation 0 almost everywhere (`scrolledUnderElevation: 0`; app bar sits on
`surface` and gets `surfaceContainer` when scrolled via `surfaceTintColor:
Colors.transparent` and `backgroundColor`). Only the FAB (level 3), menus
(level 2) and dialogs/sheets (level 3) cast shadow, using M3 defaults.

Layout: single column, max reading width 640 dp centered when the screen is wider
(tablet, landscape). Bottom padding on scrollables is 96 dp so the FAB never
hides the last row.

## 5. ThemeData assembly

```dart
ThemeData buildTheme(ColorScheme cs) => ThemeData(
  useMaterial3: true,
  colorScheme: cs,
  textTheme: appTextTheme(ThemeData(brightness: cs.brightness).textTheme),
  scaffoldBackgroundColor: cs.surface,
  // component themes: see section 6
);
```

`MaterialApp`:
`theme: AppTheme.light, darkTheme: AppTheme.dark, themeMode: ThemeMode.system`
(feature 2 wires the user's choice). Set
`SystemUiOverlayStyle` through `AppBarTheme.systemOverlayStyle` so status-bar icons
are dark on cream and light on dark.

## 6. Component rules

Each rule is a Flutter component theme value or a small widget composition.

| Component | Rule |
|---|---|
| **AppBar** | `centerTitle: false`, `backgroundColor: surface`, `scrolledUnderElevation: 0`, `surfaceTintColor: transparent`, title `titleLarge`. Actions are icon buttons with tooltips, at most 3 visible; the rest go in an overflow menu. |
| **List row (note)** | A `ListTile`-like row inside a rounded card: `Card(elevation 0, color: surfaceContainerLow, shape radius 16, margin h16 v4)`. Content padding 16. Title `titleMedium` 1 line ellipsis. Date `bodySmall` `onSurfaceVariant`. Preview `bodyMedium` `onSurfaceVariant`, 2 lines ellipsis. Trailing play button 48x48. Min height 72. |
| **Note card (summary, tasks, transcript blocks on note screen)** | `Card(elevation 0, color: surfaceContainerLow, radius 16)`, padding 16. Heading `titleSmall` in `onSurfaceVariant`, label caps not used. Transcript block is `surfaceContainerLowest`-on-`surface` with `outlineVariant` 1 dp border. |
| **FAB (Record)** | `FloatingActionButton.extended`, `backgroundColor: primary`, `foregroundColor: onPrimary`, mic icon + "Record". While recording: `error`/`onError`, stop icon, label "Stop". Size 56 high, radius 16 (M3 default). |
| **Buttons** | `FilledButton` primary action (one per view). `FilledButton.tonal` secondary. `OutlinedButton` for Copy-style neutral actions. `TextButton` for dialog cancel and inline actions. Minimum size `Size(64, 48)`. Destructive confirm uses `FilledButton` with `backgroundColor: error`, `foregroundColor: onError`. |
| **Icon buttons** | 48x48 minimum, always `tooltip`. |
| **Chips** | `AssistChip`/`FilterChip` radius 8, height 32 visible but wrapped to 48 touch target (`materialTapTargetSize: padded`). Used for language and model badges. |
| **Search field** | `SearchBar`-style field in the list body, not the app bar: `TextField`, filled `surfaceContainerHigh`, radius 28 (stadium), leading search icon, trailing clear icon when non-empty, hint "Search notes". |
| **Text field** | Outlined, radius 12, border `outline`, focused border `primary` 2 dp, error border `error`. Label above via `labelText`. |
| **Dialog** | `AlertDialog`, radius 28, `surfaceContainerHigh`, title `titleLarge`, body `bodyMedium`, actions right-aligned, max two actions (Cancel text left, confirm filled right). Destructive dialogs name what is lost. |
| **Bottom sheet** | `showModalBottomSheet`, `showDragHandle: true`, top radius 28, `surfaceContainerLow`, content padding 16, safe area, scroll controlled. |
| **Empty state** | Centered column inside the scroll area: 64 dp tinted icon circle (`primaryContainer` bg, `onPrimaryContainer` icon), `titleLarge` headline, `bodyMedium` `onSurfaceVariant` body max 280 dp wide, then an optional `FilledButton`. Key `empty-notes` / `empty-search`. |
| **Progress** | Determinate `LinearProgressIndicator`, height 8, radius 4, track `surfaceContainerHighest`, value `primary`. Indeterminate only when size is unknown. Always pair with text (bytes, percent); never color alone. Circular indicator 24 dp inline for "Transcribing". |
| **Snackbar** | Floating, `inverseSurface`/`onInverseSurface`, radius 12, duration 4 s, action `inversePrimary`. One line when possible. Errors that need action are not snackbars; they are the `ErrorCard`. |
| **Error card** | `errorContainer` bg, `onErrorContainer` text, radius 16, padding 16, leading `error`-tinted icon, title `titleSmall`, message `bodyMedium`, actions as `TextButton` styled `onErrorContainer`. Never shows raw exception text or file paths. |
| **Checkbox (tasks)** | M3 `Checkbox`, 48x48 row hit area, label `bodyLarge`. Done: strikethrough `onSurfaceVariant`. |
| **Switch/segmented** | `SegmentedButton` for Appearance and Summary model (2 or 3 options). |
| **Divider** | `outlineVariant`, 1 dp, only between settings groups; list rows use spacing instead. |

## 7. Iconography

Material Icons (already in the SDK): `mic`, `stop`, `search`, `close`,
`share`, `delete_outline`, `edit_outlined`, `play_arrow`, `settings_outlined`,
`speed`, `auto_awesome`, `cloud_download_outlined`, `lock_outline`,
`smartphone`, `storage_outlined`, `check_circle_outline`,
`error_outline`, `wifi_off`, `mic_off`. Icons are 24 dp, color `onSurfaceVariant`
unless active.

## 8. Dark theme specifics

- Dark is its own palette (section 2.1), not an inversion. Container steps get
  lighter as they rise.
- Mockups and tests must check both. The first-run and note screens must be
  viewable in dark without any color that only reads in light.
- Use `ThemeMode.system`; no brightness-specific hardcoded colors in widgets;
  read every color from `Theme.of(context).colorScheme`.

## 9. The "On this device" cue

REVIEW: subjective. A small, repeated, never-loud cue:

- Widget `OnDeviceCue`: `Row(min)` of a 16 dp `Icons.smartphone` in `primary` and
  the text "On this device" in `labelMedium`, `onSurfaceVariant`.
- Where: first-run welcome (large, with the three privacy lines), note screen
  under the "Summary" heading (text varies: "Summarized on this device"),
  while transcribing ("Transcribing on this device"), settings About
  ("Everything stays on this device. Nothing is collected."), the notes list footer (once, below
  the last note, "All notes stay on this device").
- Not a button, not tinted with a warning color, never animated. It makes a
  claim, so copy must stay true: it is true only for recording, transcription,
  summary and search. Backup export is user-initiated and a file the user
  places elsewhere; share sheets leave the phone only when the user picks a
  target. Do not use the cue on those screens.

## 10. Do and do not

- Do read colors from `ColorScheme`; do keep one filled primary action per view.
- Do not use `Colors.deepOrange` or any literal color in widgets.
- Do not use gradients, glass, or decorative shadows.
- Do not use color alone to carry state (add icon, text, or shape).
- Do not add animation that cannot be turned off; honor
  `MediaQuery.disableAnimations` (see `accessibility.md`).

## 11. Implementation order for feature 1

1. Create `lib/core/theme/app_theme.dart` with `lightScheme`, `darkScheme`,
   `appTextTheme`, `AppSpace`, `AppRadius`, `AppMotion`, `AppTheme.light`,
   `AppTheme.dark`, component themes from section 6.
2. Replace the inline `ThemeData` in `lib/app.dart`; set `darkTheme` and
   `themeMode: ThemeMode.system`.
3. Restyle notes list and note screen per `screens.md`; remove the temporary
   toolbar model/language menus from the list app bar (they move to Settings in
   feature 2; until then keep them in the overflow menu so behavior is kept).
4. Add `ErrorCard`, `EmptyState` and `OnDeviceCue` as shared widgets
   (`lib/core/widgets/`).
5. Test: both schemes pass the contrast pairs in `accessibility.md` (section 2
   table) using the same hex values.
