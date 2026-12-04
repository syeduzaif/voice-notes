# Overnight log

Newest at the bottom. Tags: `REVIEW:` owner should look, `BLOCKED:` not finished.
Entry format: `### [role] title`, then what, why, files, checks, skills used.

### [manager] Team set up
- Charter, log and six employee agents created (`.claude/agents/`).
- Starting point: `main` at `de13dd9` plus one in-progress change (edit and
  share transcript, by the product-department agent).

### [product-manager] Vision, roadmap, PRD v1, decisions D-009 to D-016
- Wrote `docs/product/vision.md`, `roadmap.md`, `prd-v1.md` (ends with the
  8-item "Build order"), appended D-009 to D-016 to `decision-log.md`, updated
  `backlog.md`. Read README, store listing, privacy policy, charter, schema.
- Why: define a finishable v1.0 that stays inside the privacy line.
- Checks: docs only; no code touched. Competitor notes are from general
  familiarity and marked unverified.
- Skills used: engineering:architecture (decision format), engineering:documentation.
- REVIEW: theme seed (orange) vs teal icon, D-010. Recommendation: keep orange
  until the designer proposes a palette.
- REVIEW: default summary model Better (1.1 GB) vs Quick, D-011. Recommendation:
  Better, with sizes shown and Skip.
- REVIEW: schema v4 for settings (D-012) and `[x] ` task prefix (D-013) are
  data-model choices; both are additive and tested.
- REVIEW: reminders excluded (D-016); pricing/monetization left to the owner.

### [ux-designer] Design system, screen specs, accessibility, mockups
- Wrote `docs/design/design-system.md` (teal and cream Material 3 theme with
  Flutter-ready `ColorScheme` light and dark, TextTheme tweaks, spacing, radius,
  motion constants, component rules, "On this device" cue),
  `docs/design/screens.md` (all PRD screens and states, copy, keys),
  `docs/design/accessibility.md` (contrast ratios computed with python3 from the
  exact hex values, 48 dp targets, 200% text, TalkBack labels, RTL, reduced
  motion) and `docs/design/mockups/*.html` (8 pages plus `index.html`, static,
  self-contained, light and dark, sample text only).
- Why: feature 1 (AppTheme) can be built directly from the documents; manager
  decision settles D-010: seed `#0E5A5E`, cream `#FFF3E0` (icon colors).
- Checks: docs and static HTML only; no app code or `tools/make_icons.py`
  touched. All text and control pairs pass 4.5:1 (3:1 for borders). Two pairs
  do not and are documented as rules: dark `primary` on `primaryContainer` is
  4.48:1 and `onSurfaceVariant` on it 4.24:1, so never use them there. Opened one
  mockup in the browser pane; the other pages were not visually reviewed.
  TalkBack and Urdu font rendering on the phone are unverified.
- Skills used: flutter-patterns, artifact-design (token and theme structure;
  mockups are repo files, not published artifacts).
- REVIEW: palette (teal primary, amber tertiary for attention, warm cream light
  surfaces `#FFF8EE`, teal-black dark surfaces `#101615`). One-file change in
  `AppTheme`.
- REVIEW: system font only, no bundled font (privacy and size rules).
- REVIEW: "On this device" cue wording and placement (first run, note summary,
  transcribing status, list footer, settings About). Used only where the claim
  is true (not on backup or share screens).
- REVIEW: spec conflict. PRD feature 2 acceptance 5 bans "account, sign-in,
  analytics, cloud" on the settings screen but its scope asks for "No account,
  no analytics, no tracking" in About. Design uses "Everything stays on this
  device. Nothing is collected." in Settings; the longer promise stays on first
  run. PM should confirm.
- REVIEW: recording is a bottom panel over the list (no new route) with a red
  Stop button; level meter shows only if the recorder exposes amplitude.
- REVIEW: search field moves from the app bar into the list body; model and
  language menus leave the list app bar (to Settings in feature 2).

### [flutter-developer] Feature 1: Visual redesign foundation (AppTheme, notes list, note screen)
- What: `lib/core/theme/app_theme.dart` (teal/cream light and dark `ColorScheme`
  copied from the design system, `appTextTheme`, `AppSpace/AppRadius/AppMotion`,
  `AppTheme.light/dark` with component themes). `lib/app.dart` now sets `theme`,
  `darkTheme`, `themeMode: ThemeMode.system` (old deepOrange seed gone).
  Shared widgets in `lib/core/widgets/`: `EmptyState`, `ErrorCard`, `OnDeviceCue`.
  `lib/core/text_direction.dart` (`contentDirection`, `hasArabicScript`) for Urdu.
  Notes list rebuilt: search field in the list body (stadium, clear icon), card
  rows (title, friendly date, 2-line preview or transcribing/failed status),
  `empty-notes` and `empty-search` states, load error card, "All notes stay on
  this device" footer, 640 dp max width, compact FAB at text scale >= 1.5,
  semantics "Delete note" action. Recording is a bottom panel
  (`lib/features/recording/ui/recording_panel.dart`: red dot, timer, red Stop).
  Note screen rebuilt: Summary, Tasks, Transcript cards, audio bar with play,
  stale banner (tertiary), `ErrorCard` for failed summary and transcription,
  Experimental badge for Arabic-script transcripts, RTL-aware text.
- Why: PRD feature 1, `docs/design/*`. Manager decisions followed: teal system,
  model/language menus kept in the list app bar plus an overflow (benchmarks,
  backup) until feature 2; no capability removed; Settings About wording not
  needed yet; theme tokens only in `lib/core/theme/`; dark follows system.
- Tests: 157 existing plus 75 new = 232, all green. New: theme contrast (both
  schemes, 4.5:1 pairs and 3:1 outline), theme/text tokens, `contentDirection`,
  recording panel, notes page (empty, items, search in body, empty-search,
  long query, long and Urdu titles at 200%, tooltips, recording flow, dark smoke,
  system brightness), note screen (order, states, Urdu, 200%, dark).
  Existing tests changed (note_detail_page_test only): the stale-banner
  "Summarize again" is now a `FilledButton.tonal` (finder type changed from
  TextButton); one `pumpAndSettle` became `pump` because the summarizing spinner
  animates. No assertion weakened.
- Checks: `dart format --output=none --set-exit-if-changed .`, `flutter analyze`,
  `flutter test --timeout 60s` all pass.
- Skills used: flutter-patterns, engineering:testing-strategy, simplify (inline
  review of own diff, no sub-agents; found nothing worth changing beyond a
  comment). code-review: own read-through only.
- REVIEW: level meter is a static row of low bars; the recorder exposes no
  amplitude and no dependency was added.
- REVIEW: Android discourages accessibility announce events, so "Recording
  started" is a live-region label on the panel, and no "stopped" announcement.
- REVIEW: Tasks on the note screen are still bullet text (checkboxes are feature
  5); rename pencil, "Type it yourself" and discard/summary dialogs restyle are
  later features. The tonal "Summarize" button hides while the stale banner shows
  its own "Summarize again".
- REVIEW: `searchOpenProvider` is now unused by the UI but kept because
  `notes_providers_test.dart` covers it; remove with its test when convenient.
- REVIEW: when editing starts, the page scrolls the transcript card into view
  (the card sits below summary and tasks).
- BLOCKED (device only): TalkBack, real 200% font, Urdu font fallback, status-bar
  icon colors and the recording panel on hardware were not checked; mockups in the
  browser pane were not compared pixel by pixel.
