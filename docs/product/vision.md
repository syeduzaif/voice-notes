# Voice Notes: vision

Status: v1 draft by product-manager, 2026-12-05. Decisions: D-009 to D-016.

## Who it is for

People who think out loud and want the result as text without handing their
voice to a server: students, freelancers, people who take notes while walking
or driving, and anyone who distrusts cloud transcription. English speakers
first (D-001). Primary platform: Android (iOS is Later).

## Job to be done

"When I have a thought or a to-do in my head, let me say it once, and later
find it as clean text with a short summary and a task list I can tick off, and
trust that nobody else ever heard it."

## The promise

- Private and on-device: recording, transcription, summary and search all run on
  the phone. No account, no ads, no analytics, no crash reporting, no cloud
  backup.
- The one network use is the one-time model download from huggingface.co. No
  note content is ever sent.
- Honest: it says when it is unsure, shows what it will download before it does,
  and never advertises what it has not measured.
- Yours: edit anything, delete really deletes, export and import with a
  passphrase only you know.

## What it is NOT

- Not a cloud or sync service, not a team tool, no sharing links.
- Not a meeting recorder with speaker labels.
- Not a multilingual product today: English first, Urdu experimental (D-001).
- Not an AI chat assistant. Summary and tasks only.
- Not monetized in v1 (no ads, no paywall; pricing is the owner's, REVIEW).

## Success measures (no analytics needed)

1. **Time to first note**: from first launch to a saved, transcribed note, on the
   owner's phone and in a closed test of 3 to 5 people with a stopwatch, with
   models already downloaded or on a good connection (target under 2 minutes
   excluding the download itself; a target, not a measurement).
2. **Corrected transcripts**: in the closed test, share of notes where the tester
   edited the transcript. Used to judge whether editing is easy to find and
   whether transcription quality is good enough. Counted by hand from
   test sessions, never by the app.
3. **Summary accuracy on the fixed test set**: tasks recovered and invented tasks
   per transcript on the fixed set (build order feature 8), re-run on each model
   change and quoted in the README only as measured.

## Competitive patterns (learned, unverified details marked)

From general familiarity, not a fresh survey (unverified): Google Recorder
and Apple Voice Memos make recording one tap and show searchable text; Otter
leads with summaries and action items but is cloud-based; Whisper-based apps
stress offline use but often have rough first runs. Pattern we copy: one-tap
record, a list that is scannable by title and date, search. Pattern we avoid:
account walls and silent uploads.
