# QA bugs (pass 1)

Reviewed `git diff main...HEAD` at a664d1e by reading the code. The `code-review`
and `security-review` skills could not run (the session folder is not a git
repo), so both reviews were done by hand on the worktree. Tests that show a bug
assert the correct behavior and are marked `skip: 'BUG QA-NNN ...'` so the suite
stays green; remove the skip when fixed.

No data-loss bug was found in the v3 to v4 migration, delete, backup round trip
or first-run flag. No new network call, permission or dependency was found.

| ID | Severity | Status | Test |
|---|---|---|---|
| QA-001 | Low | Fixed | `test/qa/late_results_test.dart` |
| QA-002 | Low | Fixed | `test/qa/late_results_test.dart`, `note_detail_page_test.dart` |
| QA-003 | Medium (honesty) | Fixed (policy and listing text updated) | none (docs) |
| QA-004 | Low | Fixed | `test/core/db/app_database_test.dart` (secure_delete) |
| QA-005 | Low | Fixed | `test/features/transcription/stale_parts_test.dart` |
| QA-006 | Low | Fixed | `test/features/transcription/stale_parts_test.dart` |
| QA-007 | Low | Fixed | `test/features/summarization/run_guard_test.dart` |
| QA-008 | Info | Open | none |

## QA-001 Late result adds a timing row to a deleted note
- Steps: record a note; while it transcribes (or summarizes), delete it; let the
  engine finish.
- Expected: delete erases the note's timing records (as `deleteNote` does) and
  nothing new appears.
- Actual: text is correctly not written, but `TranscriptionController` and
  `SummarizationController` still call `addRun` / `addSummaryRun` after the
  write was refused, so a row (model, audio length, time) is stored for the
  deleted note and shows on Benchmarks.
- Severity: Low (metadata only, no text). Fix: only add the run when
  `fillTranscript` / `saveSummary` returned true (or the note still exists).
- Tests: `BUG QA-001` and `BUG QA-001b`, skipped.

## QA-002 Summary silently dropped after an edit
- Steps: start Summarize, edit and save the transcript before it finishes.
- Expected: the user sees that the summary is out of date or it is redone.
- Actual: `saveSummary(ifTranscript:)` refuses (correct), but the run is still
  logged and the status clears with no message, so it looks as if the
  summarization did nothing. Same cause as QA-001. Fix: use the return value and
  show the stale hint.

## QA-003 Privacy policy and store text no longer match the app
- Steps: compare `docs/privacy-policy.md` with the code.
- Expected: policy describes when downloads happen and what the app can do.
- Actual: it says the speech model downloads "the first time you transcribe" and
  the language model only after the app "asks you first". First run now downloads
  both when the user taps Download and continue. It also says recordings are kept
  "to re-transcribe", but the app only transcribes a note that has no transcript
  yet (no re-transcribe). The policy still states "the only internet use is a
  one-time download", which stays true.
- Severity: Medium (honesty rule, ground rule 6). Fix text only.

## QA-004 "Erased" text can stay in the database file
- Expected: after delete, the text is unrecoverable from the app's storage.
- Actual: delete overwrites the row, and the FTS trigger removes index entries,
  but SQLite does not wipe freed pages unless `PRAGMA secure_delete` is on, and
  `openAppDatabase` does not set it. Old text can remain in free pages or the
  journal until reused. Not reachable by other apps (private storage); relevant
  only to a rooted or forensic reader. Severity: Low. Fix: set
  `PRAGMA secure_delete = ON` in the database `setup`, or word the policy as
  "removed" not "erased".

## QA-005 Cancel then immediate Download can share one `.part` file
- The cancelled run's cleanup (`_discard(part)`) may run after the new run has
  recreated the same `.part`, which makes the new rename fail ("not enough
  space"). The window is milliseconds after Cancel. Severity: Low. Fix: use a
  unique `.part` name per attempt or await the old run in `startDownload`.

## QA-006 A killed download leaves a large `.part` file
- Killing the app mid-download leaves up to about 1.1 GB until the next download
  attempt (it is never resumed or loaded, so no corruption). A user who never
  retries keeps the space. Fix: delete `*.part` in the models folder at launch.

## QA-007 Changing the summary model during a summary
- `summarizerProvider` watches the selected model and disposes the old
  summarizer on change, so a running summary may fail (shows Retry). Not data
  loss. Fix: ignore the setting change until idle, or let the running one finish.

## QA-008 Notes for the developers (no action required)
- First-run flag write failure is logged and ignored: a user with zero notes would
  see first run again. Acceptable.
- Speech model is accepted when any non-empty file exists (no size known);
  `kSpeechModelApproxBytes` is unverified (already logged by the developer).
- `LlamaSummarizer.summarize` cuts the transcript with `substring`, which could
  split an emoji; Urdu is unaffected.
- `SettingsController._changed` is one flag for all values (already logged).
- `transcriptEditProblem` has an unused `original` parameter.
