# Voice Notes: product backlog

Ordered by value for effort. The product department agent keeps this up to date.
Status: [ ] open, [x] done, [?] needs owner decision.

## Now (first five minutes of use)

- [x] **Readable notes.** (D-002, D-003; done 2026-12-05, not yet checked on a
      phone.) Title a note from the first line of its summary (fall
      back to the first words of the transcript). Show friendly dates ("Today
      3:18 PM", "Yesterday") instead of ISO strings.
- [ ] **Fix and reuse a transcript.** Edit the transcript text, copy a note, share
      a note as text. The small Whisper model makes mistakes; users must be able
      to correct them.
- [ ] **First-run model choice.** Explain the one-time downloads, offer a quick
      option (about 470 MB) and a better one (about 1.1 GB), and show download
      progress. Decide the default. (Owner decision if it changes what is
      promised in the store listing.)
- [ ] **Tasks you can tick off.** Checkboxes on the task list in a note.

- [ ] **Edit note title.** `Notes.title` is now the user override (empty means
      derive); add a rename action. Found during D-002.

## Next

- [ ] **Measure quality.** A small fixed set of recordings with expected
      transcripts and tasks, scored in a test or script, so the README and case
      study can quote real accuracy numbers.
- [ ] **Language honesty.** Keep "English first". Revisit Urdu only with a
      measured, usable model.
- [ ] **Empty and error states.** First launch with no notes, failed download,
      no internet during first setup, low storage.

## Release (owner-led, tracked here)

- [?] Public URL for the privacy policy (portfolio site, separate repo).
- [?] Icon colors vs app theme: the teal icon preview does not match the orange
      theme. Decide whether to change the theme seed.
- [ ] Screenshots and feature graphic for the store listing.
- [ ] Case study and 2-minute demo video.

## Later

- iOS build, widgets or quick-record shortcut, tags or folders, export as text
  or Markdown.
