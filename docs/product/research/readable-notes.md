# Research: readable notes (titles and dates)

Date: 2026-12-05. Scope: how a note is named and how its date is shown.

## Evidence from this app
- `Notes.title` already exists (default empty) and is in the full-text index and
  in backups, but nothing sets it. The list shows "Untitled note" for every
  note, and both screens show `createdAt.toIso8601String()`.
- The summary parser collapses the summary to one line, so "first line of the
  summary" is usually the whole summary; a cap or first sentence is needed.
- Deleting a note blanks title, transcript, summary and tasks and sets
  `deletedAt` (tombstone). Backups carry `title` as a plain field.

## Comparable apps (web search, 2026-12-05; secondary sources only)
- Apple Voice Memos: names recordings from the location by default, otherwise
  numbered; renaming is by long-press (Apple Community thread, App Store
  listing). Location naming is not an option here: it would need a new
  permission.
- Google Recorder: sources disagree. One comparison says date and time; an older
  TechRadar piece describes suggested titles. Could not verify the current
  behavior. Sources: tomsguide.com, pocket-lint.com, techradar.com,
  discussions.apple.com.
- Otter, Whisper-based apps: not looked at; not verified.

## Takeaways
- Auto-naming plus easy renaming is the norm. We have text, so a title from
  content is more useful than a number or a place.
- Not verified: how these apps format dates. The "Today / Yesterday / short
  date" pattern is a common mobile convention, chosen on judgment, not on data.
