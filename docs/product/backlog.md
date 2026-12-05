# Voice Notes: product backlog

Ordered by value for effort. The product department agent keeps this up to date.
Status: [ ] open, [x] done, [?] needs owner decision.

## Now (first five minutes of use)

- [x] **Readable notes.** (D-002, D-003; done 2026-12-05, not yet checked on a
      phone.) Title a note from the first line of its summary (fall
      back to the first words of the transcript). Show friendly dates ("Today
      3:18 PM", "Yesterday") instead of ISO strings.
- [x] **Fix and reuse a transcript.** (D-004 to D-008; done 2026-12-05, not yet
      checked on a phone.) Edit the transcript text, copy a note, share a note
      as text. The small Whisper model makes mistakes; users must be able to
      correct them.
- [ ] **First-run model choice.** (PRD v1 build #3; D-011.) Explain the one-time downloads, offer a quick
      option (about 470 MB) and a better one (about 1.1 GB), and show download
      progress. Decide the default. (Owner decision if it changes what is
      promised in the store listing.)
- [ ] **Tasks you can tick off.** (PRD v1 build #5; D-013.) Checkboxes on the task list in a note.

- [ ] **Edit note title.** (PRD v1 build #4.) `Notes.title` is now the user override (empty means
      derive); add a rename action. Found during D-002. Out of scope in the
      transcript-editing run; reuse the `editTranscript` rules (D-006:
      normalize, no write when unchanged, deleted notes ignored, `updatedAt`).

## Next

- [ ] **Persistent "summary out of date" flag.** D-004 shows the prompt only
      until the user leaves the note. A flag would need a schema change (v4);
      do it only if users miss it.
- [ ] **Optional "restore original transcript".** Needs a v4 column (D-005);
      do it with "Measure quality" if before/after pairs are wanted.

- [ ] **Measure quality.** (PRD v1 build #8; D-015.) Built: 14 synthetic fixtures and a scorer
      (docs/qa/accuracy.md). Still to do: the real-model run on the phone, then
      paste the numbers into the README table.
- [ ] **Language honesty.** Keep "English first". Revisit Urdu only with a
      measured, usable model.
- [ ] **Empty and error states.** (Empty states: PRD v1 build #1; errors: #6.) First launch with no notes, failed download,
      no internet during first setup, low storage.

## Added by PRD v1 (2026-12-05)

- [ ] **Visual redesign foundation** (build #1): theme, dark mode, list, note
      screen, empty states. D-010.
- [ ] **Settings store and screen** (build #2): schema v4. D-012.
- [x] **Storage and model management** (build #7): delete models and
      recordings. D-014. Built; on-device check still to do.
- [?] Theme seed vs teal icon (D-010 REVIEW).
- [?] Default summary model Better vs Quick (D-011 REVIEW).

## Release (owner-led, tracked here)

- [?] Public URL for the privacy policy (portfolio site, separate repo).
- [?] Icon colors vs app theme: the teal icon preview does not match the orange
      theme. Decide whether to change the theme seed.
- [ ] Screenshots and feature graphic for the store listing.
- [ ] Case study and 2-minute demo video.

## Later

- iOS build, widgets or quick-record shortcut, tags or folders, export as text
  or Markdown.
