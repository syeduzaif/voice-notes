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

### [flutter-developer] Feature 2: Settings store (schema v4) and settings screen
- What: Drift `AppSettings` table (key, value) and `schemaVersion` 4 with an
  in-place `from < 4` step (`createTable`), `onCreate` unchanged (`createAll`
  covers it). `lib/features/settings/`: `SettingsRepository` (enum names as
  values; unknown or corrupt values fall back to the default per key),
  `SettingsController`/`settingsProvider` (state updates first, then persists;
  `loaded` future), `SettingsPage`. Sections: Appearance (System/Light/Dark),
  Summary quality (Quick/Better, default Better), Transcription language
  (sheet: Auto, English, Urdu experimental) plus Speech model sheet, Backup
  (save, share, import), Benchmarks, About (version, "Everything stays on this
  device. Nothing is collected.", Privacy policy `[PUBLIC URL]` placeholder,
  `showLicensePage`). Segments become radio lists at text scale >= 1.5.
  The old `selectedSummaryModelProvider`, `selectedLanguageProvider` and
  `selectedModelProvider` keep their names and now read/write the settings, so
  the controllers use the stored choice. `app.dart` takes `themeMode` from
  settings; `main.dart` waits for the stored settings before the first frame
  (no light flash). Notes list app bar is now a single Settings icon (model,
  language, benchmarks and backup menus moved to Settings, nothing removed);
  the summary-quality popup left the note screen app bar (now only in Settings).
  `SpikeLanguage` moved to `transcription/spike_language.dart` (re-exported
  from `transcription_controller.dart`) to avoid an import cycle.
  `lib/core/app_info.dart` holds the version string (no package_info dependency).
- Why: PRD feature 2, `docs/design/screens.md` screen 7, D-010, D-011, D-012.
- Tests: 232 -> 274, all green. New: v1, v2, v3 -> v4 upgrade tests (notes, sync
  ids, search index survive; reopened database does not re-run the upgrade;
  fresh install has the table), repository (defaults, round trips, corrupt
  values, watch), provider (immediate apply, survives container rebuild,
  load race, unreadable db, controllers read stored values), screen widget tests
  (defaults, Dark applies at once and persists, corrupt value, sheets,
  benchmarks, backup dialog, licenses, forbidden words, 200% text, dark),
  backup tests (export contains no setting key or value; import leaves
  settings alone; old exports have no settings), pubspec version check.
  Existing tests changed: 3 controller tests now override `databaseProvider` with
  an in-memory db (the providers read the settings table); notes page test for
  the app bar menus now asserts the Settings icon opens Settings; note detail
  "icon buttons have tooltips" now asserts the summary-quality popup is gone.
  No assertion weakened.
- Checks: `dart format --output=none --set-exit-if-changed .`, `flutter analyze`,
  `flutter test --timeout 60s` pass (log in /tmp, not committed).
- Skills used: flutter-patterns, engineering:testing-strategy; simplify and
  code-review as my own read-through of the diff (no sub-agents).
- REVIEW: model sizes shown as the verified file sizes ("469 MB", "1066 MB"),
  matching the download dialog, not the mockup's "about 470 MB / 1.1 GB".
- REVIEW: Speech model (tiny/base/small) is persisted too (key `whisperModel`)
  and kept as a row under Language; the PRD does not list it, but removing it
  would drop a capability.
- REVIEW: no Storage row (feature 7). Backup rows keep the existing passphrase
  dialogs (restyle not part of this feature).
- REVIEW: About uses the design's wording, not the PRD's "No account, no
  analytics, no tracking" (acceptance 5 forbids those words on the screen).
- REVIEW: `kAppVersion` is a constant checked against pubspec by a test; bump
  both together.
- BLOCKED (device only): real-phone check of the migration from the installed
  v3 database, theme switch on hardware, bottom sheets with TalkBack and
  large text were not verified.

### [flutter-developer] Feature 3: First run (welcome, model choice, downloads, microphone)
- What: `lib/features/first_run/` (`first_run_controller.dart` state machine and
  providers, `first_run_page.dart` four steps). `ModelDownloader.ensure` gained
  `onProgress`, `DownloadCancelToken` (aborts the connection at once, removes
  `.part`), `expectedBytes` (exact size check, replaces a wrong-sized file only
  after a complete download), classified failures (`ModelDownloadFailure`:
  network, server, storage, incomplete), a 60 s stall timeout, and `.part`
  cleanup on every failure. Stream to `.part`, verify, rename is unchanged; a
  leftover `.part` is discarded, never resumed or loaded. Flag `firstRunDone` in
  `AppSettings` (schema stays 4) via `SettingsRepository`. `main.dart` decides
  before the first frame (`firstRunPending`: flag absent AND no notes at all,
  deleted notes count; a returning user gets the flag set silently);
  `VoiceNotesApp(showFirstRun:)` swaps to the notes list when done.
  Summary choice is written to settings on tapping Download (Better preselected,
  D-011). Files go to the same folders the summarizer and transcriber read
  (`LlamaSummarizer.modelPath`, `WhisperController.getPath`), so `isReady` finds
  them. Nothing downloads before the tap; leaving the screen (provider disposal)
  cancels. Skip saves the flag and starts nothing.
- Why: PRD feature 3, `docs/design/screens.md` section 1, D-004, D-011.
- Tests: 274 -> 337, all green. New: downloader progress, cancel mid-stream,
  cancel before request, wrong/right size, stale `.part`, 404/503, refused
  connection, dropped connection, stall, unwritable destination; controller
  state machine (no request before tap, Quick/Better files and sizes, progress,
  failure and retry only the failed file, cancel, dispose, double tap, skip,
  microphone order, `firstRunPending` incl. returning users and broken db,
  `isReady` after a first-run download); widget tests per step (privacy copy,
  sizes, preselection, 0/50/100 percent, semantics value, error card, cancel
  snackbar, auto-advance 600 ms and reduced motion, rationale before the
  permission call, denial, 200% text, 48 dp, dark, in-app handover); repository
  flag; backup export excludes the flag. Existing tests changed: backup test
  list of forbidden keys gained `firstRunDone`; nothing weakened.
- Checks: `dart format --output=none --set-exit-if-changed .`, `flutter analyze`,
  `flutter test --timeout 60s` pass.
- Skills used: flutter-patterns, engineering:testing-strategy, simplify (4
  review agents; applied keyed flag query, `LlamaSummarizer.modelPath`, bucketed
  progress when total unknown, parallel startup reads), code-review (applied
  double-tap race fix and stall timeout).
- REVIEW: sizes use the app's binary MB format ("1066 MB", "469 MB"), not the
  mockup's "1.1 GB / 470 MB"; button reads "Download 1140 MB".
- REVIEW: speech model size `kSpeechModelApproxBytes` (77,691,713) is recalled,
  UNVERIFIED; only labels use it, the real Content-Length drives the progress
  bar. Speech file is checked by Content-Length only (as before).
- REVIEW: no package can open Android app settings or tell "permanently
  denied", so a denial shows text on how to enable it plus Continue (spec had an
  "Open settings" button; needs a dependency).
- REVIEW: Cancel snackbar says "Cancelled. No partial file is kept." because a
  finished speech file is kept (a valid file, not "nothing stored").
- REVIEW: Skip goes to the notes list without the microphone step; the system
  prompt then appears on first Record as before.
- REVIEW: simplify findings not applied (larger refactor, low value): string
  ids for the two download items, one-shot `cancelled`/`finished` state flags,
  `firstRunPending` as a free function.
- REVIEW: code-review also flagged pre-existing issues outside this feature:
  whitespace-only transcript edit shows "Could not save" (note_detail_page),
  one `_changed` flag in SettingsController drops other stored values if a
  choice is made before load completes, ignored `saveSummary` result.
- BLOCKED (device only): real huggingface.co download, airplane mode, low
  storage, app kill mid-download, system microphone prompt, TalkBack, real 200%
  font and the layouts on hardware were not verified.

### [manager] iOS simulator attempt
- Raised the iOS deployment target to 15.6 (Podfile and Xcode project); the
  speech plugin `whisper_ggml` requires it. `pod install` and compilation now
  succeed.
- BLOCKED: the iOS simulator build cannot link. `ffmpeg_kit_flutter_new_min`
  (a dependency of `whisper_ggml`) ships only a device framework, no simulator
  slice: "Building for 'iOS-simulator', but linking in dylib ... built for 'iOS'".
  A real iPhone build is not affected, but a simulator build needs the plugin
  replaced or forked, which is not a safe overnight change.
- REVIEW: this is also the plugin behind the Kotlin Gradle plugin warning. Dropping
  `ffmpeg_kit` (we already record 16 kHz mono WAV) would help iOS, size and future
  Flutter builds. Worth a spike after v1 (check what whisper_ggml needs it for).
- Workaround for seeing the UI without a device: render real screens to PNG from
  widget tests (see the UI screenshot harness entry).

### [ux-designer + qa-engineer + flutter-developer] UI screenshot harness and visual review
- Added `test/tools/ui_screenshots_test.dart` and `test/tools/screenshot_support.dart`.
  Skipped unless `SCREENSHOTS=1` (20 tests show as skipped in a normal run, no time
  cost). Renders real screens with the real theme to `docs/design/actual/*.png`
  (61 images, 7.3 MB): first run (welcome, choice, download, download failed,
  microphone), notes list (populated incl. long title, Urdu, transcribing, failed;
  empty; no results; recording), note screen (full, editing, stale summary, summary
  error, transcription error, Urdu), settings, share sheet, rename and delete
  dialogs, benchmarks. Light, dark, text scale 2.0 and a 360x640 phone.
  Run: `SCREENSHOTS=1 flutter test --timeout 120s test/tools/ui_screenshots_test.dart`.
- Review in `docs/qa/ui-review.md`. Fixed six real defects (red Delete confirm per
  the design system, rename helper text clipped, error-card button alignment, RTL
  task checkbox, duplicate list preview, "Summarized on this device" shown with no
  summary). Added 2 tests. Suite: 396 passing, 20 skipped (harness).
- REVIEW: items left unchanged in the review doc (two Record buttons on the empty
  state, "Tap to retry" copy, static dots in the recording panel, 2.0-scale list
  titles clipped to one line by spec, three exits on the download failure screen).
- BLOCKED (cannot verify here): Urdu on a real Android font (Nastaliq from macOS was
  used), real device, animations, TalkBack.
- Skills used: flutter-patterns, engineering:testing-strategy.
- Checks: dart format, flutter analyze, flutter test --timeout 60s all pass.
## QA pass 1 (qa-engineer, branch overnight/qa)

- Did: wrote `docs/qa/test-plan.md` (per feature plus the manual phone
  checklist) and `docs/qa/bugs.md` (QA-001 to QA-008) after reviewing
  `git diff main...HEAD` by hand (the code-review and security-review skills
  could not run: session folder is not a git repo). Used engineering:testing-strategy
  and flutter-patterns for the plan and tests.
- Added tests only, in `test/qa/`: `late_results_test.dart`,
  `edit_rules_test.dart`, `first_run_flag_test.dart`, `downloader_edge_test.dart`.
  Two tests are skipped with `BUG QA-001` (they assert correct behavior).
- No `lib/` or existing test edited. No data-loss, network, permission or
  dependency problem found.
- REVIEW: QA-003 privacy policy no longer matches first run downloads and
  mentions a re-transcribe feature that does not exist.
- REVIEW: QA-001 (timing row for a deleted note) and QA-004 (`secure_delete` not
  set, so "erased" text may linger in free pages) are for the flutter-developer.
- BLOCKED (device only): see the manual checklist in `docs/qa/test-plan.md`.
- Suite note: widget tests (notably `first_run_page_test`) were very slow and one
  timed out at 10 minutes while other flutter processes were running on the
  machine; see the report for the rerun result.

### [manager] Features 4 and 5, QA merge, privacy text
- The developer run for bug fixes plus features 4 and 5 finished its commits
  (`669c221`, `c198737`, `eb74765` bug fixes; `fdb5145`, `916f420`, `6f76d26`
  features) but hung on its final test run for hours; I stopped it and verified
  the result myself: format and analyze clean, 394 tests passing, then 396 after
  the UI review.
- Feature 4, edit note title: rename dialog on the note screen; clearing the
  field returns to the derived title (`rename_note_dialog.dart`, `title_edit.dart`).
- Feature 5, tick-off tasks: `[x] ` prefix per D-013 (`task_list.dart`); share
  text marks tasks as `- [x]` / `- [ ]`; a new summary asks before replacing
  ticked tasks; search and backup round trips tested with ticks and custom titles.
- Merged `overnight/qa` (QA-001 to QA-008, regression tests under `test/qa`).
- QA-003 fixed: `docs/privacy-policy.md` and `docs/store-listing.md` now describe
  the first-run download flow (downloads only start when the user taps
  Download; skipping keeps ask-before-download on demand) and no longer mention
  "re-transcribe".
- REVIEW: QA-001, 002, 004 to 007 are low severity and still open
  (`docs/qa/bugs.md`).

### [flutter-developer] QA fixes (QA-001, 002, 004 to 007) and feature 6 (error, offline and permission states)
- QA fixes, one commit each group, regression tests, all marked Fixed in `docs/qa/bugs.md`:
  QA-001 no timing row unless the result was stored (QA-001 tests un-skipped);
  QA-002 a dropped summary logs no run and sets `SummaryStatus.dropped`, the note
  screen shows a persistent hint (replaces the old snackbar; one existing
  assertion moved); QA-004 `PRAGMA secure_delete = ON` in the database setup
  (file test fails without it; migration and FTS tests pass with it on, added
  `AppDatabase.file`); QA-005 `ModelDownloader.ensure` waits for an earlier
  attempt at the same file (static in-flight map) so two runs never share a
  `.part`; QA-006 `removeStaleParts` at app start (only `*.part`, skips files
  of a running download, never finished models); QA-007 `RunGuard`: a replaced
  summarizer is disposed only after its running summary ends.
- Feature 6: `ErrorCard` extended (`ErrorCard.copy`, icon, title+message as one
  live region, key `error-<id>`), `lib/core/widgets/error_copy.dart` holds all
  fixed copy (screens.md 11), `showErrorDialog`. Applied to: first-run download
  (offline vs failed vs not enough space naming the size, Retry, "Choose faster
  summaries", "Continue without it"), first-run microphone, notes list load
  error and failed/empty row text, note screen (transcription failed, no speech
  found with Retry/Try again and "Type it yourself", summary failed), recording
  (microphone off and could-not-start in a bottom sheet, save failure), backup
  export/import (wrong passphrase with Try again, damaged, too new, generic),
  and a startup "Could not open your notes" card with Retry (`lib/startup.dart`).
  New: `TranscriptionStatus.empty`, `RecordingStatus.saveFailed`,
  `BackupCryptoFailure`, `BackupVersionException`, `StorageProbe`.
- Existing tests moved legitimately: first-run error text (offline and space
  cards), one summarization controller assertion (dropped status), one note
  screen assertion (hint key), first-run tests now inject a fake storage probe.
- Privacy: no dependency, permission or network call added; `test/privacy_test.dart`
  asserts only `model_downloader.dart` creates an HTTP client and no networking,
  analytics or settings-opener package exists.
- REVIEW: no "Open settings" button. The `record` plugin cannot tell denied from
  permanently denied and opening system settings needs native code or a package,
  so the card explains the path as text (Settings, Apps, Voice Notes, Permissions).
- REVIEW: free space is read with the system `df -k` (no plugin); returns null on
  any problem, then the download just starts and a full disk is reported when it
  happens. Unverified on a real Android device. "Manage storage" action omitted
  because the storage screen (feature 7) does not exist yet; "Choose Quick" is
  worded "Choose faster summaries" to match the choice screen.
- REVIEW: list row copy changed from "Tap to retry" to "Open the note to retry".
- Test note: a widget test that runs a stored transcription through
  `tester.runAsync` while the note page is open hung (harness only); those tests
  drive the retry from a button instead.
- BLOCKED (cannot verify here): device microphone prompt and settings path,
  `df` on Android, TalkBack announcements, backup import dialogs through the
  real file picker (only the error mapping and the dialog are tested).
- Skills used: flutter-patterns, engineering:testing-strategy, simplify (dead
  `announcement`, repeated size and smaller-model logic folded, id compare not
  identity, parallel start-up checks), code-review (no findings).
### [release-engineer] Release workflow, versioning, changelog, build health (branch overnight/release)
- What: `.github/workflows/release.yml` (tag `v*`: tag-vs-pubspec check, Flutter
  3.47.6 same as `ci.yml`, JDK 17, pub get, build_runner, format, analyze, test,
  signing decision, `flutter build appbundle` and `apk`, upload artifacts). Signs
  with the upload key only if all four secrets exist: keystore decoded to
  `$RUNNER_TEMP`, `android/key.properties` written at build time (gitignored),
  both deleted in an `always()` step, nothing echoed. Without secrets it builds
  with the debug fallback already in `build.gradle.kts`, emits a warning
  annotation and a summary line "NOT store-ready", and names the artifact
  `...-DEBUG-SIGNED-not-store-ready`. No GitHub release is created: on a public
  repo that would publish the artifacts, so the owner decides that by hand.
  `docs/release/RELEASING.md` (secrets via `gh secret set`, release steps, checks,
  owner-only steps, keystore backup). Version `0.2.0+2` in `pubspec.yaml` and
  `kAppVersion`. `CHANGELOG.md` lists features 1 to 5 plus fixes. Features 6, 7 and
  8 are listed as not built (6 has no commit or log entry). `docs/store-listing.md`
  release checklist rewritten (icon is done, was stale as "missing").
- Checks: ruby YAML parse of `release.yml` OK (python3 has no yaml module);
  compared structure against `ci.yml`; `dart format` clean; `flutter analyze` no
  issues; `flutter test --timeout 60s` on `app_info_test` and `settings_page_test`
  15 passed; full suite 417 passed, 22 skipped (screenshot harness). The workflow itself has
  NOT been run (needs a pushed tag); no secret added, no release build run.
- Skills used: engineering:deploy-checklist, engineering:documentation.
- REVIEW: `flutter pub outdated`: 13 packages behind, none urgent. Direct:
  `whisper_ggml` 2.10.0 -> 2.14.0 and `llamadart` 0.25.0 -> 0.25.1 (patch).
  Recommendation: after release 0.2.0 is verified on the phone, try llamadart
  0.25.1 alone (low risk, summary quality check). Try whisper_ggml 2.14.0 in a
  spike only, since it may pull a newer ffmpeg plugin and change the iOS and
  Android native builds and the APK size; check the 65 MB budget and that
  nothing new touches the network. Transitive `ffmpeg_kit_flutter_new_min`
  2.1.0 (3.7.2 resolvable, 4.0.0 latest) is held back by `whisper_ggml`. No
  package is marked discontinued in `pubspec.lock`. Nothing upgraded.
- REVIEW: Kotlin Gradle plugin warning. It comes from `ffmpeg_kit_flutter_new_min`
  (an old plugin build script) and does not fail the build today (the app uses
  KGP 2.4.0). Risk: a future Flutter or AGP/Gradle bump may turn it into an
  error. Recommendation: leave until a Flutter upgrade is planned; the durable fix
  is to stop depending on ffmpeg (the app records 16 kHz mono WAV already), see
  the entry "iOS simulator attempt".
- REVIEW: iOS simulator link failure (`ffmpeg_kit` ships a device-only framework).
  Real-iPhone builds are unaffected, simulator builds cannot link. Also, iOS has
  not been tested on a device and the store text is Android only. Recommendation:
  v1.0 is Android-only; after v1 spike a `whisper_ggml` fork or version without
  ffmpeg, which also helps APK size.
- REVIEW: the release workflow runs the full test suite (the same as CI) and a
  cold Gradle build with NDK 29 and native llama.cpp assets; expect a long first
  run, 90 minute timeout set. Build times and size on CI are unverified.
- REVIEW: size 65 MB APK / 51 MB bundle was measured on 0.1.0 and not remeasured.
- REVIEW: `ci.yml` uses `actions/checkout@v5` and I reused it; `setup-java@v4`
  and `upload-artifact@v4` are as in CI conventions. Pin by SHA if you want
  stricter supply-chain safety (not done).
### [technical-writer] README, case study, demo script, release notes draft
- What: rewrote `README.md` (privacy promise, feature list, 4 screenshots from
  `docs/design/actual/`, build, test and screenshot harness, architecture, measured
  results kept exact, testing and CI, signing, known limits). Added
  `docs/case-study.md`, `docs/demo-video-script.md` (2 minutes) and
  `docs/release/notes-draft.md` (0.2.0). Test counts are stated as of `e21aec4`
  (396 passing, 20 skipped).
- Why: honest docs for a hiring manager and a curious user. Only what exists on this
  branch is described; storage management (feature 7) and the accuracy set
  (feature 8) are listed as not built; iOS is called unverified.
- Checks: docs only, nothing run. Facts checked against `lib/`, `android/`,
  `pubspec.yaml`, `.github/workflows/ci.yml`, commit messages and the log.
- Skills used: engineering:documentation.
- REVIEW: the "stale APK" story from the brief is not in the repo, README or log, so
  the case study omits it (HTML comment marks the spot). Owner to supply it.
- REVIEW: the app version is 0.1.0 in pubspec and `app_info.dart`; release notes
  say 0.2.0. The release engineer must bump both together (a test compares them).
- REVIEW: the 186 MB to 65 MB split (about 68 MB of unused runtimes, about 48 MB of
  32-bit and x86 libraries) is taken from code comments, not re-measured here.
- REVIEW: the case study says Vulkan was not benchmarked; no record of a Vulkan
  run exists in the repo.
- REVIEW: `docs/store-listing.md` was not edited (it was synced in e21aec4).
- Contact details: only `[CONTACT EMAIL]` placeholders; no personal details added.
### [flutter-developer] Features 7 and 8: storage and model management, accuracy test set (branch overnight/product-build)
- What (7): Settings gets a "Storage and models" row that opens `StoragePage`
  (`lib/features/storage/`). It shows a total with a stacked bar and a text legend,
  one row per model (size, "Downloaded" / "Not downloaded" / "In use"), an
  "Unfinished download" row (`.part` files) with Remove, the recordings total with
  "n notes have audio", and the notes database size with the note count. Sizes
  come from `dart:io` only. Delete asks first (names the size, says notes are not
  affected); Cancel deletes nothing; the button is disabled while any transcription
  or summary runs. After a delete the summarizer provider is invalidated, so the
  loaded engine is released and the next summary hits the existing "Download
  summary model?" dialog (`isReady` is false). Failures show fixed `ErrorCopies`
  text (`storageReadFailed`, `storageDeleteFailed`, `recordingDeleteFailed`), never
  the exception. A note with a recording gets a "More options" menu with "Delete
  recording only" (D-014): confirm with the size, file removed, `audioPath` set to
  null by `NotesRepository.clearAudio`, transcript, summary and tasks kept, the
  player disappears.
- Safety: models are deleted by id (`speech-tiny`, `summary-qwen15`), resolved to
  the paths the model store reports, never by a path from the UI. A recording is
  deleted only if it lies inside `<documents>/audio`; anything else is refused and
  the note keeps its reference. `removePartials` reuses `removeStaleParts` (only
  `*.part`, skips running downloads). The database and notes are never touched
  from this screen. No new dependency, permission or network use.
- What (8): `test/fixtures/accuracy/` holds 14 synthetic notes (2 with no tasks;
  fictional names, no contact data, checked by a test) with `transcript`,
  `expected_summary_keywords`, `expected_tasks`, `must_not_invent`. Pure Dart
  scorer `lib/features/accuracy/accuracy_scorer.dart`: word error rate, summary
  keyword recall, fuzzy task match (Dice on content words, threshold 0.6, one to
  one), invented count, forbidden words, no-task failure rule, Markdown row and
  table with "not measured". `accuracy_fixtures.dart` loads fixtures and result
  files; `tool/score_accuracy.dart` prints the table for on-phone output.
  `docs/qa/accuracy.md` explains the rule, the run, and the result file format.
  README gets a table whose every cell says "not measured". No accuracy number is
  claimed anywhere.
- Files: `lib/features/storage/*`, `lib/features/accuracy/*`, `tool/score_accuracy.dart`,
  `lib/features/notes/data/notes_repository.dart` (countNotes, audioPathOf,
  clearAudio), `lib/features/notes/ui/note_detail_page.dart` (menu),
  `lib/features/settings/ui/settings_page.dart` (row), `lib/core/widgets/error_copy.dart`,
  tests under `test/features/storage/` and `test/features/accuracy/`, docs
  (`docs/qa/accuracy.md`, README, CHANGELOG, backlog).
- Checks: `dart format --output=none --set-exit-if-changed .` clean, `flutter analyze` no issues, `flutter test --timeout 60s` 523 passed, 20 skipped (was 471; +52: storage format 2, service 6, recording deletion 4, storage page 8, note menu 4, settings row 1, accuracy scorer and fixtures 27). README and case study test counts updated to 523. One existing test moved
  legitimately: `settings_page_test` "Save backup asks for a passphrase" now calls
  `ensureVisible` because the new Storage row shifts the list.
- Skills used: flutter-patterns, engineering:testing-strategy, simplify (dropped an
  unused `expectedBytes` field), code-review (own diff, findings below).
- REVIEW: no "Download" button on a "Not downloaded" row and no trailing size
  summary on the Settings row (screens.md 8 and 7 ask for them). The download UI
  lives in the first-run controller; reusing it in a second full-screen route was
  not worth the risk overnight. The row says "It downloads when needed" instead.
- REVIEW: the speech model has no ask-before-download path. `WhisperTranscriber`
  downloads it silently on the next transcription (existing behavior, also true
  before first-run downloads). After deleting it, the next recording starts a
  silent download of about 78 MB. The delete dialog says so. Recommendation: add
  the same "Download speech model?" dialog before transcription if you want
  parity with summaries.
- REVIEW: "Delete recording only" is disabled when the note has no transcript (the
  text-keeping promise would be empty) and while it transcribes.
- REVIEW: speech models other than the selected one are listed only when their
  file exists. Sizes use binary units (Better shows 1.0 GB, matching 1066 MB).
- REVIEW: scorer threshold 0.6 is strict: true synonyms ("Get milk" for "Buy milk")
  count as missed plus invented, so scores err low.
- BLOCKED (cannot verify here): real file sizes and deletes on Android, the
  speech and summary models actually released after delete, TalkBack on the new
  screen, and any real model accuracy (fixtures are scored only with canned
  outputs).
