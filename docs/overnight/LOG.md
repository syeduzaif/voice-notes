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
