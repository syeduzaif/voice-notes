# Accuracy test set

A fixed set of 14 synthetic notes and a scorer, so summary and task quality can
be quoted from a measurement instead of a feeling (PRD v1 feature 8, decisions
D-015). **Nothing here has been run against a
real model yet.** The tests use canned outputs to prove the scorer is right; they
say nothing about how good Whisper or Qwen are. Every accuracy cell in the README
stays "not measured" until you paste a real run.

## What is in the set

`test/fixtures/accuracy/NN_name.json`, one note per file, all written for this
purpose (no recordings, no real people, no contact data; a test checks for
emails, phone numbers and links):

| Field | Meaning |
|---|---|
| `id`, `title` | Stable name of the note. |
| `transcript` | What the speaker says. This is also the reference for the word error rate. |
| `expected_summary_keywords` | Words a good summary mentions. Each appears in the transcript (tested). |
| `expected_tasks` | The tasks a good output lists. `[]` for notes with nothing to do (2 of 14). |
| `must_not_invent` | Words the transcript never says; a summary or task containing one fails the note. |

## What is scored

- **Transcript:** word error rate (WER) of the speech model's text against
  `transcript`: word-level edit distance over reference words, after lower-casing
  and dropping punctuation. Lower is better; it can exceed 100%.
- **Summary keywords:** the share of `expected_summary_keywords` found in the
  summary (whole words or phrases).
- **Tasks:** recall (expected tasks found) and invented (produced tasks that match
  no expected task). A note with no expected tasks that gets any task counts as
  a failure, not a pass.

### How tasks are matched (the fuzzy rule, D-015)

Both texts are normalised: lower case, no leading bullet or `[x] ` / `[ ] `, no
punctuation. Then stop words (the, to, and, my, need, remember ...) are removed
and a plural "s" is dropped. The **Dice score** of the two word sets
(`2 x shared / (words in a + words in b)`) must be **at least 0.6**
(`kTaskMatchThreshold` in `lib/features/accuracy/accuracy_scorer.dart`).
Examples: "Call the dentist" and "Call dentist now" score 0.8 (match); "Buy milk"
and "Buy batteries" score 0.5 (no match). Each expected task matches at most one
produced task. The rule is strict on purpose: a true synonym ("Get milk" for
"Buy milk") counts as one missed and one invented task, so the scores err low,
never high. Change the threshold only with a written reason.

## Run the scorer in CI / locally

```
flutter test test/features/accuracy
```

Covers the fixtures (count, shape, no personal data) and the scorer with canned
outputs: a perfect output gives recall 1.0 and 0 invented, half the tasks give
0.5, an extra task is invented, casing, punctuation and `[x] ` are ignored, and a
no-task note with an invented task fails.

## Score a real run from the phone

1. Install a build on the phone yourself (not done by the overnight team). For
   each fixture, paste the `transcript` into a new note (or speak it) and let the
   app summarize it with the model you want to measure. To measure the speech
   model too, read the transcript aloud, in a quiet room, and copy the text the
   app produces.
2. Copy the results into a JSON file on your computer, one entry per fixture id.
   Use `reply` for the raw model reply, or `summary` and `tasks` for what the note
   screen shows. `transcript` is optional and enables the WER column:

   ```json
   {
     "model": "Better (1.5B)",
     "outputs": {
       "groceries": {
         "reply": "SUMMARY: Pick up milk, eggs and bread.\nTASKS:\n- Pick up milk, eggs and bread\n- Buy batteries for the remote",
         "transcript": "I need to pick up milk eggs and bread ..."
       },
       "calm-day": { "summary": "A sunny walk by the river.", "tasks": [] }
     }
   }
   ```

   A fixture you leave out is not scored (the tool lists it); it is never counted
   as perfect. Score all 14 for a number you can quote.
3. Run:

   ```
   dart run tool/score_accuracy.dart better.json quick.json
   ```

   It prints a Markdown table (one row per file, "not measured" where nothing was
   given) and lists each note that did not pass.
4. Paste the table into the README under "Measured results", and write the date,
   phone model and app version next to it. Only paste what you ran; leave other
   cells "not measured". Do not round up.

Everything is local: the scorer and the tool read files and print text. They make
no network call and send nothing anywhere.

## Limits

- 14 short English notes are a smoke test, not a benchmark. A difference of one
  task between two models is noise.
- Synthetic, typed text has no accents, noise or hesitation in the audio, so the
  WER from reading these aloud is better than WER on real speech.
- Urdu is not scored (out of scope in the PRD).
