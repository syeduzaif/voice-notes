# Measured results

Device: motorola edge 2024, Android 14, arm64. These are early numbers: **debug
build, one run each**, so treat them as rough.

## Transcription (whisper.cpp)

Every transcription is stored and shown on the Benchmarks screen as a
real-time factor (RTF = engine time / audio time; below 1.0 is faster than real
time). Download time is excluded.

| Model | Language | Audio | Engine time | RTF | Output |
|---|---|---|---|---|---|
| tiny | English | 8.8 s | 2.2 s | 0.25 | 57 chars (accuracy not judged) |
| tiny | Auto | 11.6 s | 4.3 s | 0.37 | 114 chars, mostly correct, all in Latin letters |
| base | Urdu | 12.0 s | 13.4 s | 1.12 | 15 chars (unusable) |

Mixed Urdu + English speech was used for the Auto and Urdu runs.

- `tiny` + Auto passed the decision gate (RTF well below 0.7, mostly correct
  text) and is the default. English is the supported language; other
  languages and mixed speech are best effort and not a feature.
- `base` + Urdu was slower than real time and produced almost no text. Two
  variables changed at once, so the cause is not isolated.
- Model sizes on disk: tiny 77,691,713 B, base 147,951,465 B. `small` (~470 MB)
  not yet tested.
- `whisper_ggml.transcribe()` does not download the model and swallows native
  errors (returns null). That is why the app downloads explicitly.

## Summarization (llama.cpp, Qwen2.5 Instruct 4-bit)

Same device and a 235-character test transcript; debug build, one run per model.
The transcript came from `tiny` and contained Whisper errors ("be next in a
voice" for "send the invoice").

| Model | File size | Load | Generate | Tasks | Quality on the test note |
|---|---|---|---|---|---|
| qwen2.5-0.5b | 469 MB | 2.0-2.5 s | 3.2-4.7 s | 6 | 3 correct, 1 loose guess, 2 junk ("Buy lunch plan", "Next week") |
| qwen2.5-1.5b | 1.04 GB | 5.8 s | 9.2 s | 4 | 4 correct, matched the 4 things in the note; repaired "mind me" to "book dentist" |

- The 0.5B model ignored a described `SUMMARY:`/`TASKS:` format (0 tasks). A
  worked example fixed the format but leaked its content until it was replaced
  with an unrelated one plus a use-only-what-was-said rule.
- 1.5B is about 2x slower and 2.2x larger but far more faithful. It is the
  default ("Better"); 0.5B is "Quick".

## Size and speed of the release build

- Release APK: 186 MB down to 65 MB (arm64 only, llama.cpp CPU runtime only).
  On a release build the 1.5B summary took 10-11 s, the same as before the
  change. A "compact" CPU profile would save about 10 MB more but doubled
  generation time, so it is not used.

## Backup

- Export took 814 ms on the same phone (debug build).

## Accuracy on the fixed test set

Not run yet. Fill this table from `dart run tool/score_accuracy.dart` after a
run on the phone (see `docs/qa/accuracy.md`); until then every cell stays
"not measured".

| Model | Fixtures | Transcript WER | Summary keywords | Task recall | Invented tasks | Tasks invented on no-task notes |
|---|---|---|---|---|---|---|
| Quick (0.5B) | 0 | not measured | not measured | not measured | not measured | not measured |
| Better (1.5B) | 0 | not measured | not measured | not measured | not measured | not measured |

## Not measured yet

Release-build transcription timings, warm runs, `base` + Auto, `small` memory
use, battery cost, and summary accuracy on a fixed test set. Nothing about
accuracy should be read into the tables above beyond what they say.
