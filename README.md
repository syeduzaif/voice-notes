# Voice Notes Local

Privacy-first voice notes: record, transcribe and summarize **entirely on the
phone**. No account, no server. Flutter, Riverpod, Drift (SQLite).

> Status: scaffold (week 1 of 4). Transcription and summarization are not
> implemented yet. The core loop: record → transcribe → summarize → search.

## Develop

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # generates *.g.dart
flutter analyze
flutter test --coverage
flutter run
```

## Layout

- `lib/core/db/` Drift database (soft-deleted notes, for later restore/sync)
- `lib/features/notes/` repository, Riverpod providers, UI
- `test/` unit tests against an in-memory database

## On-device AI notes

On-device models can't run on simulators; test on a physical device and record
model size, latency per minute of audio, RAM and battery in the case study.

## Transcription spike (week 1)

Engine under test: `whisper_ggml` (whisper.cpp). Device: motorola edge 2024,
Android 14, arm64. All timings below are from a **debug** build, one run each,
so treat them as rough; re-measure on a release build before quoting.

- Every transcription is stored in `TranscriptionRuns` and shown on the
  speedometer screen as a real-time factor (RTF = engine time / audio time;
  below 1.0 is faster than real time). Download time is excluded.
- Models and language are switchable in the app bar (tiny / base / small;
  Auto / English / Urdu) so combinations can be compared on a real phone.

### Results so far

| Model | Language | Audio | Engine time | RTF | Output |
|---|---|---|---|---|---|
| tiny | English | 8.8 s | 2.2 s | 0.25 | 57 chars (accuracy not judged) |
| tiny | Auto | 11.6 s | 4.3 s | 0.37 | 114 chars, mostly correct, all in Latin letters |
| base | Urdu | 12.0 s | 13.4 s | 1.12 | 15 chars (unusable) |

Mixed Urdu + English speech was used for the Auto and Urdu runs.

### Findings

- `whisper_ggml.transcribe()` does **not** download the model (`initModel` only
  builds the path) and swallows native errors, returning null. We download
  explicitly with `ModelDownloader` (stream to `.part`, verify Content-Length,
  rename) so a truncated file can never be loaded.
- Forcing English on mixed Urdu/English speech is wrong. Auto-detect with
  `tiny` gave mostly correct text, written in Latin letters, not Urdu script.
  Spelling of Urdu words is not guaranteed to be consistent.
- `base` + Urdu was slower than real time and produced almost no text. Two
  variables changed at once, so the cause is not isolated.
- Model sizes on disk: tiny 77,691,713 B, base 147,951,465 B. `small` (~470 MB)
  not yet tested.
- Android: needs NDK 29 (pinned), release also needs the INTERNET permission
  (model download only). Debug APK ~275 MB; release arm64 APK ~87 MB.
- `ffmpeg_kit_flutter_new_min` (pulled in by the plugin) applies the Kotlin
  Gradle plugin and triggers a Flutter deprecation warning.

### Decision gate

`tiny` + Auto passes: RTF well below 0.7 with mostly correct text. Keep `tiny`
+ Auto as the default; English is the primary supported language, Urdu/mixed is
best effort. Still to do: release-build timings, warm runs, `base` + Auto,
`small` memory check.

## Summarization spike (week 2)

Engine: `llamadart` (llama.cpp, GGUF) on-device, Qwen2.5 Instruct 4-bit. Same
device and 235-character test transcript; debug build, one run per model, so
treat timings as rough. The transcript itself came from `tiny` and contained
Whisper errors ("be next in a voice" for "send the invoice").

| Model | File size | Load | Generate | Tasks | Quality on the test note |
|---|---|---|---|---|---|
| qwen2.5-0.5b | 469 MB | 2.0-2.5 s | 3.2-4.7 s | 6 | 3 correct, 1 loose guess, 2 junk ("Buy lunch plan", "Next week") |
| qwen2.5-1.5b | 1.04 GB | 5.8 s | 9.2 s | 4 | 4 correct, matched the 4 things in the note; repaired "mind me" to "book dentist" |

### Findings

- The 0.5B model ignored a described `SUMMARY:`/`TASKS:` format (0 tasks). A
  worked example fixed the format but leaked its content ("call plumber at
  noon") until the example was replaced with an unrelated one plus a
  use-only-what-was-said rule.
- 1.5B is about 2x slower and 2.2x larger but far more faithful. Both fit in
  memory on the test phone (motorola edge 2024).
- Default summary model is 1.5B (switchable to 0.5B on the note screen).
- Model files are downloaded once with a size check, behind a confirm dialog;
  summaries run automatically only if the model is already on the phone.
- DB upgraded v1 -> v2 in place on a real phone with existing notes (verified).
- First native build downloads a ~38 MB llamadart native bundle from GitHub;
  slow connections stall the first build for minutes, later builds are cached.

### Open items

- One note, one run each: build a small fixed set of test transcripts with
  expected tasks to measure accuracy instead of judging by eye.
- Release-build timings, memory use and battery cost are not measured yet.

## Editing and sharing a note

- The transcript can be edited on the note screen. Saves are guarded in the
  repository (no empty text, 50,000-character limit, deleted notes ignored; a
  late transcription or summary never overwrites an edit); an edit moves
  `updatedAt`, so backups and search follow. After an edit the app offers
  "Summarize again" but never runs it by itself. The original machine text is
  not kept (decisions D-004 to D-007 in `docs/product/decision-log.md`).
- Copy or Share builds plain text (title, date, summary, tasks, transcript;
  the user picks the parts) and hands it to the clipboard or the Android share
  sheet. No network call. Not yet checked on a real phone.

## Search and backup (week 3)

### Full-text search

- SQLite FTS5 index (`notes_fts`, `unicode61` tokenizer, external content kept
  in sync by triggers) over title, transcript, summary and tasks. Results are
  ranked best-match first; every word must match and words match as prefixes.
- Query words are quoted before they reach FTS5, so punctuation, quotes and
  operators like `AND` or `NEAR(` cannot break the query (tested).
- Urdu script is searchable (tested).

### Stable note identity and database v3

- Notes get a `syncId` (random UUIDv4) so the same note is recognised across
  phones and backups; the local autoincrement id is not stable.
- Schema v3 upgrades in place: existing rows are backfilled with sync ids and
  the search index is built. Verified on a real phone with existing notes.

### Encrypted backup (export / import)

- Backup = text only (title, transcript, summary, tasks, timestamps, deletion
  tombstones). Audio recordings and benchmark runs are not included.
- Encryption: AES-256-GCM, key from the passphrase with Argon2id (19 MiB, 2
  passes, pure Dart in a background isolate). The file header, including the KDF
  parameters, is authenticated, so tampering with it fails decryption.
  Parameters in an untrusted file are range-checked before any work is done.
  Measured: export took 814 ms on a motorola edge 2024 (debug build).
- The passphrase is never stored; a forgotten passphrase cannot be recovered.

### Merge rules (last writer wins, per note)

| Situation | Result |
|---|---|
| Note unknown on this phone | added |
| Same content | unchanged |
| Different content, backup newer | updated from backup |
| Different content, this phone newer or tied | this phone's version kept |
| Newer delete vs older edit | the later change wins (and vice versa) |

Importing the same backup twice is a no-op (tested). Restoring never detaches
a local audio file from its note. There is no per-field merge: two edits to one
note on different phones keep only the newer one, and the dialog reports how
many such conflicts were resolved each way.
