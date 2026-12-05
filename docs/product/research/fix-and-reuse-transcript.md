# Research: fix and reuse a transcript

Date: 2026-12-05. Scope: editing transcript text, and copying or sharing a note.

## Evidence from this app (verified in the code)
- The transcript is one text column on `Notes`; summary and tasks are separate
  columns made from it. The summarizer reads only the first 3000 characters
  (`LlamaSummarizer.maxTranscriptChars`) and a run takes about 10 s (README).
- Search is an FTS5 index kept in sync by UPDATE triggers, so an edit reaches
  search with no extra code. Backups carry the transcript as a plain field and
  merge by `updatedAt` (last writer wins), so an edit must move `updatedAt`.
- Delete blanks the text and sets `deletedAt`; writes to a deleted note are
  ignored. Audio is not part of backups.
- Races that exist today: a transcription or summary that finishes after the
  user changed the note writes on top of it.
- `share_plus` is already a dependency (used for backup files); the clipboard
  comes from `flutter/services`. No new package, no new permission.

## Comparable apps
- Not looked up on the web in this run, so nothing about Google Recorder, Apple
  Voice Memos or Otter is claimed here. Not verified. Common knowledge only
  (unverified): voice apps with transcripts usually allow text correction and
  a share or copy action. Treat this as a convention, chosen on judgment.

## Takeaways
- Fixing a word matters more than keeping the machine text; the recording is
  the original.
- The summary should not change behind the user's back, and must not trigger a
  big download; a prompt is enough.
- Letting the user choose the parts shared makes the privacy effect visible.

## Not verified
- Behavior on a real phone: keyboard, the Android share sheet, the clipboard
  notice on newer Android, long-text editing performance.
- The 50,000-character limit is an estimate for about an hour of speech.
