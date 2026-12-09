# Changelog

All notable changes to Voice Notes. Format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow the
`version:` in `pubspec.yaml` (`name+build`).

## [0.2.1] - build 3

### Changed

- The Privacy policy row in Settings now opens the policy page in the browser
  (copies the address if no browser can open it).

v1.0 features are tracked in `docs/product/prd-v1.md`.

## [0.2.0] - build 2 (Internal testing, 7 Dec 2026)

### Changed

- Removed Urdu from the Transcription language list: it was unreliable and the
  app is English only. A stored Urdu choice reads back as Auto. Existing Urdu
  notes still display right to left and can be searched.

### Added
- First-run flow: welcome, summary-model choice (Better 1.5B preselected, Quick
  0.5B offered), download progress with cancel, and a microphone explanation
  before the system prompt. Nothing downloads until you tap Download; Skip is
  available.
- Settings screen: appearance (System, Light, Dark), summary quality,
  transcription language and speech model, backup (save, share, import),
  benchmarks, and About (version, privacy statement, licenses). Settings are
  stored on the device (database schema v4, upgraded in place).
- Rename a note title; clearing the field returns to the automatic title.
- Tick off tasks on the note screen. Shared text marks tasks `- [x]` / `- [ ]`.
  Generating a new summary asks before replacing ticked tasks.
- Edit the transcript, and copy or share a note as plain text.
- New launcher icon (cream microphone on deep teal).
- Clear error, offline, low-storage and permission messages with next steps
  (Retry, Continue without it, Type it yourself) on first run, the note screen,
  recording, backup import and export, and app start. Fixed wording; raw error
  text is never shown.
- Storage screen (Settings, Storage): sizes of the downloaded models, recordings
  and notes database; delete a downloaded model after a confirm (blocked while a
  transcription or summary runs; the next summary asks before downloading
  again); remove unfinished downloads; delete one note's recording and keep its
  text (note screen menu).
- Fixed accuracy test set: 14 synthetic notes with expected tasks and keywords,
  and a scorer (word error rate, summary keywords, fuzzy task match) with a
  command-line tool, `docs/qa/accuracy.md`. No model result is claimed.
- Release pipeline: `.github/workflows/release.yml` on `v*` tags, and
  `docs/release/RELEASING.md`.

### Changed
- New teal and cream visual design with light and dark themes that follow the
  system; restyled notes list (search field in the list, card rows, empty
  states) and note screen (summary, tasks and transcript cards). Recording is a
  bottom panel.
- The notes list app bar is now a single Settings icon; the model, language,
  benchmarks and backup menus moved into Settings. Nothing was removed.
- Model downloader: exact size check, classified failures (network, server,
  storage, incomplete), 60 second stall timeout, partial files removed on every
  failure.
- iOS deployment target raised to 15.6 (needed by the speech plugin).

### Fixed
- Erased note text no longer lingers in free database pages (secure delete is on).
- A transcription or summary that finishes after a note was deleted no longer adds
  a timing record.
- A summary dropped because the transcript was edited now shows a hint and logs
  no run.
- Cancel then Download no longer lets two downloads share one partial file, and
  stale partial files are cleaned up at app start.
- Changing the summary model during a summary no longer stops the running one.
- A settings choice made before settings finished loading no longer discards
  the other stored settings.
- A late summary that could not be saved is reported instead of treated as saved.
- Transcript save decides refusal or no-op before writing.
- Privacy policy and store text now describe the first-run download flow.
- Visual fixes from the screenshot review: red delete confirmation, rename
  helper text, right-to-left task rows, error card alignment, duplicate list
  preview, summary cue only shown when a summary exists.

### Known limitations
- Verified by tests only, not on a phone: the v3 to v4 migration on the
  installed database, TalkBack, 200% system font, Urdu font rendering, and real
  model downloads over a network. See `docs/qa/test-plan.md`.
- The iOS simulator build does not link (see "Known limits" in the README); a real
  iPhone build is unaffected. iOS has not been tested on a device.
- Urdu transcription remains experimental. Open low-severity bugs are listed in
  `docs/qa/bugs.md`.

## [0.1.0] - build 1

First working version: record, on-device transcription (English first, Urdu
experimental), on-device summary and task list, search, delete, and encrypted
backup and restore. See the README for the measured spike results.
