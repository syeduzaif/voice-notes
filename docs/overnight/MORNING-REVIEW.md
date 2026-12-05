# Morning review

Written by the engineering manager. Branch: `overnight/product-build`, pushed, with
**draft PR #1** into `main` (https://github.com/syeduzaif/voice-notes-local/pull/1).
`main` is untouched. Nothing is in the Play Store, nothing was signed or published.

## The short version

All 8 features in the v1.0 plan are built, tested and committed, plus the redesign,
the team's product and design documents, QA, release engineering, and a README and
case study. **523 tests pass** (20 more are the screenshot harness, off by
default); format and analyze are clean. The manager re-ran the whole suite after
every merge instead of trusting the agents' reports.

**What is NOT verified: anything on a real phone.** The phone was not connected to
the Mac all night and day, and the iOS simulator cannot link (see below). The only
visual check is 61 rendered screenshots (real widgets, real theme, sample data) in
`docs/design/actual/`. They look good, but a real device may differ. The first
thing to do is install it and use it.

## What was built

| Area | What you get |
|---|---|
| Design | teal and cream identity, light and dark; icon is a cream mic above text lines on teal |
| Notes list | card rows, search field in the list, readable titles and friendly dates, empty and no-result states, recording panel |
| Note screen | summary, tick-off tasks, transcript cards; edit transcript, edit title, copy and share, delete that really erases, delete a recording but keep the text |
| First run | privacy welcome, model choice (Better 1.5B or Quick 0.5B), download with progress, Cancel, Retry and Skip, microphone explanation |
| Settings | appearance, summary quality, language, speech model, backup, **storage and models** (sizes, delete a model), benchmarks, about |
| Errors | one consistent error card: offline, low storage, download failed, microphone off, no speech found, summary failed, bad backup, database failed to open |
| Quality | 523 tests incl. database upgrades v1 to v4, backup round trips, late results after edit or delete, privacy test (only the downloader touches the network); 14-fixture accuracy scorer (no numbers claimed) |
| Privacy | no analytics, accounts or new permissions; Android cloud backup turned off; secure delete on |
| Release | `v*` tag workflow that signs only if the 4 secrets exist; `docs/release/RELEASING.md`; version 0.2.0+2; `CHANGELOG.md` |
| Docs | README rewrite, `docs/case-study.md`, `docs/demo-video-script.md`, store listing, privacy policy, product docs and a decision log (D-001 to D-016+) |

## First thing to do in the morning

1. Plug in the phone, then `adb devices` should show it.
2. Install the build from this branch **over** your current app (keeps notes). The
   committed branch builds signed with your upload key, which Android refuses to
   install over the debug-signed app. Use the debug-signed build I made:
   `adb install -r build/overnight/final-0.2.0-arm64.apk` (see "Builds" below).
3. Run the manual checklist in `docs/qa/test-plan.md`: upgrade over the real v3
   database (your notes must survive), first run on a fresh install is skipped for
   you because you have notes (test it on a spare install or after clearing data
   only if you accept losing notes: **export a backup first**), airplane mode,
   mic denied, dark mode, 200% font, Urdu text.
4. Look through `docs/design/actual/` and `docs/design/mockups/index.html`.
5. If you like it: review the PR, then merge it on GitHub. If not, tell me what to
   change.

## Decisions I made for you (change any of them)

1. Teal everywhere, replacing the orange theme.
2. First run preselects the **Better** summary model (about 1.1 GB); nothing
   downloads until you tap Download; Quick is one tap away.
3. Settings are stored in a database table (schema v4), not a new package.
4. Task ticks are stored as an `[x] ` prefix in the existing tasks column.
5. Delete really erases the text and recording; only an empty tombstone remains so
   backups still carry the deletion.
6. Titles are derived from the summary at display time; typing a title overrides.
7. Android cloud backup is off, so notes never go to your Google account.
8. v1.0 is **Android only**.

## Known problems and open items

- **iOS:** the simulator build cannot link because `ffmpeg_kit` (pulled in by
  `whisper_ggml`) ships only a device framework. A real iPhone build is untested.
  Dropping `ffmpeg_kit` after v1 would fix this and the Android Kotlin Gradle
  plugin warning (a future Flutter version may make that warning an error).
- **Speech model has no ask-before-download** after you delete it (it downloads
  about 78 MB on the next transcription). The delete dialog says so.
- **Not built:** a Download button on "Not downloaded" model rows; an "Open
  settings" button for denied microphone permission (needs a package); the live
  recording level meter (static placeholder); task reminders (need a permission,
  excluded on purpose).
- **Strict task matching** in the accuracy scorer counts a synonym as a miss.
- **13 packages are behind**; none urgent. Upgrade `llamadart` on its own after
  checking APK size. Do not bump Flutter (CI pins 3.47.6).

## Owner-only steps (I did not touch these)

1. Back up the upload keystore and `android/key.properties` (outside the repo).
2. Add the four GitHub secrets for signed releases (commands in `RELEASING.md`).
3. Play Console account, closed-testing requirement (check current numbers).
4. Host the privacy policy at a public URL; fill `[PUBLIC URL]`, `[CONTACT EMAIL]`
   and the effective date in `docs/privacy-policy.md`.
5. Store assets: feature graphic, at least 2 screenshots; Data safety form.
6. A second, lower-memory phone test.
7. The stale-APK story in the case study is a marked gap (not recorded anywhere).

## Where everything is

- Decisions and everything the team did: `docs/overnight/LOG.md` (search `REVIEW:`).
- Product: `docs/product/`. Design: `docs/design/`. QA: `docs/qa/`.
  Release: `docs/release/`, `CHANGELOG.md`.
- The team: `.claude/agents/` (restart the session once for them to appear as
  agent types; they ran as general-purpose agents following these files).

## Machine note

The Mac was overloaded for hours (load above 13): several test runs stalled, one
developer run hung for hours until I killed a stuck test process, and the QA agent's
full-suite run never finished. Final numbers above are from my own full runs.
