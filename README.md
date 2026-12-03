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
