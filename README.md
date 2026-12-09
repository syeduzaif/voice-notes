# Voice Notes Local

Record a thought, get the text, a short summary and a task list. All of it is
done **on the phone**. There is no account, no server, no ads, no analytics and
no crash reporting.

Most voice-note apps send your audio to a cloud service. Notes are often
private (health, money, work, family), so this app is built around one rule:
nothing leaves the device. The only network call in the app is the one-time
download of the speech and language models from huggingface.co, and it starts
only when you tap Download.

Flutter, Riverpod, Drift (SQLite), whisper.cpp for speech, llama.cpp for
summaries. Android first. English only: Urdu was removed from the language list.

**Status:** Android, in closed testing on Google Play (version 0.2.1); not on the
public store yet. iOS builds compile but have not been verified on a device.
MIT licensed. Case study:
[syeduzaif.github.io/work/voice-notes](https://syeduzaif.github.io/work/voice-notes/).

<p>
<img src="docs/design/actual/notes-populated-light.png" width="23%" alt="Notes list with search, a transcribing note and a failed one">
<img src="docs/design/actual/note-full-light.png" width="23%" alt="A note with summary, tick-off tasks and recording">
<img src="docs/design/actual/first-run-2-choice-light.png" width="23%" alt="First run: choose the summary model and see its size">
<img src="docs/design/actual/settings-light.png" width="23%" alt="Settings: appearance, summary quality, language, backup">
</p>

Screenshots are real screens rendered by the app's own widget tests with sample
data (see "Screenshots" below). They are not photos of a phone.

## What the app does today

- Record a note (16 kHz mono WAV) and play it back.
- Transcribe on the device (Whisper `tiny`, `base` or `small`; Auto or English).
- Summarize on the device into a short summary plus tasks (Qwen2.5 Instruct,
  "Quick" 0.5B or "Better" 1.5B).
- Tick tasks off. Rename a note, or clear the name to return to the automatic
  title.
- Edit the transcript. The app marks the old summary as out of date and offers
  "Summarize again"; it never re-runs it by itself.
- Full-text search across title, transcript, summary and tasks.
- Copy or share a note as plain text, choosing which parts to include.
- Delete a note for real: text and recording are erased.
- Encrypted backup to a file, and import with a merge.
- First-run flow (privacy welcome, model choice with sizes, download progress
  with Cancel and Retry, microphone explanation, Skip).
- Settings: light, dark or system theme, summary quality, language, speech model,
  backup, benchmarks, about.
- A Benchmarks screen shows the real-time factor of every transcription so you
  can see how fast your own phone is.

- Settings > Storage shows what the app uses (models, recordings, notes), deletes a
  downloaded model after a confirm (it is downloaded again when needed), removes
  unfinished downloads, and a note's menu can delete just its recording and keep
  the text.
- A fixed set of 14 synthetic notes with a scorer for summaries, tasks and word
  error rate (`docs/qa/accuracy.md`). It is a tool; no model result is in the
  repo yet.

## Check the privacy claim yourself

"Nothing leaves the device" is something you can verify in the code:

- `test/privacy_test.dart` fails the build if any file other than
  `model_downloader.dart` creates an HTTP client, or if a networking,
  analytics, crash-reporting or link-opening package is added to `pubspec.yaml`.
- The model downloader runs only after you tap Download, and checks the exact
  file size before a model can be loaded.
- Android auto backup is off, so the notes are not copied to a Google account.
- The published policy is at
  <https://syeduzaif.github.io/voice-notes/privacy/> (source:
  `docs/privacy-policy.md`).

## Build and test

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # generates *.g.dart
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test --timeout 60s          # add --coverage if you want lcov
flutter run                          # on a physical Android phone
```

Notes for building:

- Flutter 3.47.6 (pinned in CI). Android needs NDK 29 (pinned, required by
  `whisper_ggml`).
- The first native build downloads a ~38 MB llama.cpp bundle from GitHub; it
  can stall for minutes on a slow connection, later builds are cached.
- On-device models cannot run on simulators. Use a physical phone.
- Release APK: `flutter build apk --release --split-per-abi`. About 65 MB.
- iOS: the deployment target is 15.6 and `pod install` works, but the iOS
  simulator build cannot link (see "Known limits"). The iOS build has not been
  verified on a device.

### Screenshots

Rendering real screens to PNG needs no device:

```bash
SCREENSHOTS=1 flutter test --timeout 120s test/tools/ui_screenshots_test.dart
```

It writes light, dark, large-text and small-phone images to
`docs/design/actual/`. Without `SCREENSHOTS=1` those 20 tests are skipped.

## Architecture

```
lib/
  core/            database, theme, shared widgets, small helpers
  features/
    notes/         repository, providers, list and note screens, title and task rules
    recording/     recorder, playback, recording panel
    transcription/ Whisper wrapper, model downloader, benchmarks
    summarization/ llama.cpp wrapper, prompt, output parser
    backup/        crypto, file format, merge rules, export and import
    settings/      settings repository and screen
    first_run/     first-run state machine and screens
```

- **State:** Riverpod providers per feature. Controllers (recording,
  transcription, summarization, first run, settings) hold UI state; repositories
  hold the rules.
- **Database:** Drift over SQLite, schema v4 with in-place upgrades from v1, v2
  and v3. Each upgrade has a test that builds an old-version database with
  notes in it, opens it with the current code and checks nothing was lost
  (`test/core/db/app_database_test.dart`, `test/features/settings/`). Notes
  carry a random `syncId` so the same note is recognised across phones and
  backups. Search is an FTS5 index kept in step by triggers.
- **Guards in one place:** the rules that protect user data (no empty
  transcript, 50,000-character limit, a late transcription or summary never
  overwrites an edit, writes to a deleted note are ignored) live in the SQL
  write inside `NotesRepository`, not in screens, so any caller is safe.
- **On-device speech:** `whisper_ggml` (whisper.cpp). The model is downloaded by
  our own `ModelDownloader`: stream to a `.part` file, check the exact size,
  then rename. A half-downloaded file can never be loaded. It supports
  progress, cancel, a 60 s stall timeout and classified failures.
- **On-device summaries:** `llamadart` (llama.cpp, GGUF) running Qwen2.5
  Instruct 4-bit, CPU only. The parser turns the model output into a summary and
  task lines; tasks are stored one per line, a done task has an `[x] ` prefix
  (no schema change, old backups import as all open).
- **Derived titles:** a note's title is computed when shown (user title, else the
  first sentence of the summary, else the first words of the transcript, else
  "Untitled note"). Nothing is stored, so it can never go stale.
- **Delete:** deleting blanks title, transcript, summary and tasks, removes the
  recording file and timing rows, and keeps an empty **tombstone** row. The
  tombstone lets a backup restore delete the note on another phone instead of
  bringing it back.
- **Encrypted backup:** text only (no audio, no benchmark runs, no settings).
  AES-256-GCM, key from the passphrase with Argon2id (19 MiB, 2 passes, pure
  Dart in a background isolate). The header, including the KDF parameters, is
  authenticated and range-checked before any work. The passphrase is never
  stored; a forgotten one cannot be recovered.
- **Merge, last writer wins per note:** unknown note is added; same content is
  unchanged; different content takes the newer `updatedAt`; this phone wins ties;
  the later of a delete and an edit wins. Importing the same file twice changes
  nothing (tested). There is no per-field merge.
- **Privacy in the platform config:** Android auto backup is off
  (`allowBackup="false"` plus data-extraction rules), so notes are not copied to a
  Google account behind the user's back.

## Measured results

Measured on one phone (motorola edge 2024, Android 14), mostly on a debug build,
one run each, so read them as indications and not benchmarks. Full tables and
what is not measured yet are in [`docs/measurements.md`](docs/measurements.md).

- **Speech:** Whisper `tiny` ran at a real-time factor of 0.25 to 0.37 (below 1.0
  is faster than real time) and is the default.
- **Summaries:** the 1.5B model took about 9 s and was far more faithful than
  the 0.5B (3 to 5 s), which often broke the output format. 1.5B is "Better",
  0.5B is "Quick".
- **Size:** the release APK went from 186 MB to 65 MB (arm64 only, CPU runtime
  only).
- **Backup:** an encrypted export took 814 ms.

## Testing and CI

At the time of writing **534 tests pass and 21 are skipped** (the screenshot
harness, which only runs with `SCREENSHOTS=1`, and tests that describe known
bugs). Run
`flutter test` for current numbers.

- Unit tests for the repository rules, merge, crypto, summary parser, title and
  task rules, downloader (including cancel, wrong size, dropped connection,
  stall) and the database upgrades from v1, v2 and v3 to v4.
- Widget tests for every screen, including dark mode, 200% text, Urdu text and
  failure states. Widget tests that use Drift streams unmount the page at the end
  so they cannot hang; this came from a real problem (see the case study).
- `test/qa/` holds regression tests from a QA review. Two tests are skipped on
  purpose: they describe two known low-severity bugs (QA-001) and pass once
  those are fixed. See `docs/qa/bugs.md`.
- Native speech and summary engines are not exercised in CI. Their behavior is
  covered by the measurements above and by hand on a phone.
- CI (`.github/workflows/ci.yml`, GitHub Actions, Flutter 3.47.6): generate code,
  `dart format` check, `flutter analyze`, `flutter test --coverage`, coverage
  summary. It does not build the APK or run on a device.

## Release signing

Release builds are signed with an upload key when `android/key.properties`
exists. That file and the keystore are git-ignored and are never in the repo or
in CI. Without it (CI, a fresh clone) the release build falls back to the debug
key so it still builds, but that APK is not a store build. The release steps are
in `docs/release/RELEASING.md`; the store listing text is in
`docs/store-listing.md`.

## Known limits

- English only. Urdu was removed from the language list (D-017) because it
  mostly came out in Latin letters or as little text. Auto can still pick up
  other languages, unmeasured. Existing Urdu notes still display right to left
  and search works (tested); display on a real Android Urdu font was not
  checked.
- Android first. The iOS target is 15.6; the iOS simulator build cannot link
  because `ffmpeg_kit_flutter_new_min` (pulled in by `whisper_ggml`) ships only a
  device framework. A real iPhone build was not tried here, so iOS is
  **unverified**.
- The better summary model is a 1.1 GB download; the app shows sizes first.
- Summaries only read the first 3000 characters of a transcript.
- Editing a note on two phones keeps only the newer edit.
- Audio is not in backups, and the original machine transcript is not kept after
  an edit (the recording is, until deleted).
- Deleted text can remain in free database pages until reused (`secure_delete`
  is not set, QA-004). Other apps cannot read that storage.
- The privacy policy is live at https://syeduzaif.github.io/voice-notes/privacy/ (source: `docs/privacy-policy.md`;
  the two must be kept in step).
- Not yet checked on a real phone: the latest redesign, first-run downloads,
  TalkBack, the migration from an installed v3 database. See `docs/qa/test-plan.md`.

## More

All documentation is indexed in `docs/README.md`.

- Case study: `docs/case-study.md`
- Measurements: `docs/measurements.md`
- Product: `docs/product/` (vision, PRD, decision log)
- Design: `docs/design/` (design system, screens, accessibility, mockups)
- QA: `docs/qa/`

## License

MIT, see `LICENSE`. The speech and summary models are downloaded at runtime and keep their own licences.
