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

Engine under test: `whisper_ggml` (whisper.cpp), model `tiny`, English.

- Every transcription is stored in `TranscriptionRuns` and shown on the
  speedometer screen as a real-time factor (RTF = engine time / audio time;
  below 1.0 is faster than real time).
- The plugin downloads the model on first use, so ignore the first run.
- Findings so far (no physical Android device attached yet, so no RTF numbers):
  - Compiles for Android; needs NDK 29 (pinned in `android/app/build.gradle.kts`).
  - Debug APK is ~275 MB (bundled FFmpeg + native libs, all ABIs). Measure the
    release, per-ABI size before deciding.
  - Pulls in `ffmpeg_kit_flutter_new_min`, which applies the Kotlin Gradle
    plugin and emits a Flutter deprecation warning.
- Decision gate: if RTF on a mid-range phone is not clearly below 1.0 with
  `tiny`/`base`, fall back to the platform speech recognizer.
