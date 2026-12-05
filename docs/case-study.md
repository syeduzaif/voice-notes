# Case study: Voice Notes Local

A voice-notes app where the recording, the transcript, the summary and the task
list are all made on the phone, and nothing is sent anywhere.

Facts here come from the repository, its commit messages and logs. Anything I
could not check is marked **(unverified)**. Measured numbers are copied from the
README and were taken on one phone, one run each, mostly on a debug build.

## The problem

People record voice notes about things they would not type into a cloud form:
appointments, money, health, work. The common apps send audio to a server to
transcribe it. I wanted to see whether a phone alone could do the whole job well
enough: record, transcribe, summarize, pull out tasks, search, back up.

## Constraints

- **Privacy is a hard line.** No account, no ads, no analytics, no crash
  reporting, no cloud backup. The only network call is a one-time model download
  that the user starts.
- **One developer, one test phone** (motorola edge 2024, Android 14, arm64).
  Everything about speed is a measurement on that phone.
- **Size.** A store APK that is not absurd, and models the user can choose.
- **Honesty.** English only, because that is what the measurements
  support. Urdu was offered as experimental, then removed (D-017).

## Decisions and trade-offs

### On-device instead of cloud
Gain: audio and text never leave the phone, and the app works offline once the
models are there. Cost: a first-run download (about 78 MB for speech, 469 MB or
1.04 GB for summaries), slower and less accurate results than a large cloud
model, and battery use that I have not measured yet.

### Model size against speed
Speech: `tiny` + Auto ran at a real-time factor of 0.25 to 0.37 with mostly
correct text; `base` + Urdu ran at 1.12 and produced 15 characters. `tiny` is the
default. Summaries: the 0.5B model took 3.2-4.7 s but ignored the output format
and produced junk tasks; the 1.5B took 9.2 s, was far more faithful and even
repaired a Whisper error ("mind me" to "book dentist"). The 1.5B is the default
("Better") and 0.5B is offered as "Quick". The cost is a 1.1 GB download, so the
app shows sizes before downloading and has a Skip.

### CPU only, and a compact profile I rejected
The summary library bundles several runtimes, including LiteRT-LM, Vulkan and
WebGPU, that this app never uses. I ship only the llama.cpp CPU runtime and only
arm64 libraries. On a release build the 1.5B summary still took 10-11 s, the
same as before. A "compact" CPU profile saved about 10 MB more but **doubled**
generation time, so I did not use it. I did not benchmark Vulkan on the phone, so
I cannot say whether the GPU would have been faster **(unverified)**; I removed it
for size, with CPU speed already acceptable.

### 186 MB to 65 MB
Release APK went from 186 MB to 65 MB with two changes: drop the unused runtimes
(about 68 MB, from a comment in `pubspec.yaml`) and package arm64 only, which
removes 32-bit and x86 copies of ffmpeg (about 48 MB, from a comment in
`build.gradle.kts`). Android needs 64-bit for new store apps and every recent phone
is arm64, so the trade-off is that old 32-bit phones are not supported.

### Derived titles
Every note showed "Untitled note" because nothing ever set a title. Options were:
store a generated title, ask the model for one (another on-device run), or compute
it when shown. I compute it: the user's title if set, else the first sentence of
the summary, else the first words of the transcript. No schema change, backups
and search untouched, and it cannot go stale when a summary is regenerated. I
gave up searching the derived title as such (it already searches the text it comes
from).

### Real delete, with tombstones
The first version had no way to delete a note, which the privacy-policy draft
flagged as a release blocker. Deleting now blanks title, transcript, summary and
tasks, removes timing rows and the recording file, and leaves an empty
**tombstone** row. Why not remove the row: a later backup restore from another
phone would bring the note back. The tombstone makes the delete travel. Writes to
a deleted note are ignored, so a transcription that finishes late cannot bring
the text back.

### Encrypted backup, no cloud
Backup is a file the user saves or shares. AES-256-GCM, key from a passphrase with
Argon2id (19 MiB, 2 passes, pure Dart in a background isolate). The header with
its parameters is authenticated, and parameters in an untrusted file are range
checked before any work. Export took 814 ms on the phone (debug build). The cost:
a forgotten passphrase cannot be recovered, and the pure-Dart key derivation is
slower than native. Merge is last writer wins per note, with a table of cases
and a test that importing the same backup twice changes nothing. There is no
per-field merge, so two edits to one note on two phones keep only the newer.

### Schema migrations with tests
The database went from v1 to v4 as features landed (sync ids and search index in
v3, a settings table in v4). Each step is an in-place upgrade and has a test that
creates an old database with notes in it, upgrades it and checks the notes, sync
ids and search index survived. Task completion is a `[x] ` prefix in the existing
tasks text, to avoid a new table; the cost is that a new summary clears ticks (the
app asks first).

### Privacy by default, down to the OS
The app sets Android's `allowBackup` to false with data-extraction rules so the
notes database is never copied to a Google account. See the story below.

## What went wrong and how it was found

**Android would have uploaded the notes to the cloud.** Android backs up app data
to the user's Google account by default. Reading the app against its own privacy
promise showed that "nothing leaves the device" was false by default. Fix:
`allowBackup=false` plus extraction rules, and the policy now says so
(`b1c0bd1`). The same review found the release blockers: no delete, a default
launcher icon, no public policy URL.

**The missing delete feature.** Found in that same review, not by a user. The
notes could be created and never removed. Fixed in `acfe498`, checked on a phone,
and tests rose from covering 67.8% to 79.0% of lines.

**The simulator would not link.** I wanted to see the UI without a device. Raising
the iOS target to 15.6 made the build compile, then linking failed:
`ffmpeg_kit_flutter_new_min`, a dependency of the speech plugin, ships only a
device framework. A real iPhone build is not affected **(unverified, not tried)**.
Fixing it means replacing or forking a plugin, which was not a safe change. What
I did instead: render the real screens to PNG from widget tests, with the real
theme and sample data (`test/tools/ui_screenshots_test.dart`). That review found
six real defects (a wrong-colored delete confirm, a clipped helper text, a
misaligned error button, a checkbox on the wrong side in right-to-left text, a
duplicated preview and a "summarized on this device" label with no summary), which
were fixed.

**Tests that hung.** Widget tests that listen to database streams kept running
when a page was not unmounted, and one final test run of a feature branch hung for
hours until it was stopped; the machine was also overloaded (load average above
13). The rule now: unmount the page at the end of such tests, give provider tests a
live listener, and always run with `--timeout 60s`. I re-verified the result by
hand (format and analyze clean, 394 tests, then 396).

**A library that hides its failures.** `whisper_ggml.transcribe()` does not
download the model and returns null on native errors. Early runs looked like
silent failure until the cause was found. The app downloads explicitly and
verifies the size, so a truncated file can never be loaded.

**A prompt that leaked.** The 0.5B summary model ignored a described format. A
worked example fixed the format but the model copied its content ("call plumber at
noon") into real summaries. Replacing the example with an unrelated one plus a
"use only what was said" rule fixed it.

**Late results racing with the user.** QA found that a transcription or summary
finishing after an edit or a delete could overwrite the edit or leave a stray
timing row. The overwrite is guarded in the SQL write; the stray row is a known
low-severity bug (QA-001).

<!-- REVIEW: the brief mentioned a "stale APK" story. The repository, README and
LOG have no record of it, so it is not told here. Owner: add it in your own words
if you want it in the case study. -->

## Results

Copied from the README (one phone, one run each, mostly debug builds):

| Thing | Result |
|---|---|
| tiny, English, 8.8 s of audio | 2.2 s, RTF 0.25 |
| tiny, Auto, 11.6 s | 4.3 s, RTF 0.37, mostly correct |
| base, Urdu, 12.0 s | 13.4 s, RTF 1.12, unusable |
| 1.5B summary, release build | 10-11 s |
| Release APK | 186 MB to 65 MB |
| Backup export | 814 ms (debug) |
| Tests at the 0.2.0 build | 523 passing, 20 skipped (screenshot harness) |

Not measured: release-build transcription timing, battery, memory, and
accuracy on a fixed test set.

## What I would do next

1. Build the fixed accuracy test set (synthetic transcripts with expected tasks)
   so summary quality is a number, not an impression.
2. Storage and model management: show and remove models and recordings.
3. Measure release-build timings, memory and battery on the phone, and try
   Vulkan to see whether it earns its size.
4. Replace or drop `ffmpeg_kit` (the app already records 16 kHz mono WAV): it
   would help iOS linking, APK size and Flutter upgrades. Check what the speech
   plugin needs it for first.
5. Set `secure_delete` so "erased" text is wiped from free pages (QA-004), and fix
   the open low-severity QA bugs.
6. Verify on a real phone: the new screens, first-run downloads, TalkBack, the
   upgrade from an installed v3 database, Urdu on a real Android font.
7. A real iPhone build, then decide whether to ship iOS.
