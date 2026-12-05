# Morning review

Written by the engineering manager, then updated on 6 Dec after the first
phone session. Branch: `overnight/product-build`, pushed, with **draft PR #1**
into `main` (https://github.com/syeduzaif/voice-notes-local/pull/1). `main` is
untouched. Nothing is in the Play Store, nothing was signed or published.

## The short version

All 8 features in the v1.0 plan are built, tested and committed, plus the
redesign, the team's product and design documents, QA, release engineering, and
a README and case study. **530 tests pass** (20 more are the screenshot
harness, off by default); format and analyze are clean.

**The app has now run on a real phone** (Motorola Edge 2024, over USB). Your 5
notes survived the upgrade, and most of the manual checklist was walked through
(table below). Six fixes (eight commits) came out of that session, listed under
"Changed after the phone session".

## Phone results (6 Dec)

| Check | Result |
|---|---|
| Upgrade over the old database (`install -r`) | Pass: notes, summaries, recordings kept; first run did not appear |
| Dark mode (system) | Pass |
| 200% font | Pass after a fix (note title was cut at 3 lines) |
| Search | Pass |
| Settings, Storage screen | Pass (real numbers: models 1.7 GB) |
| Backup export | Pass: encrypted file (`VNB1` header) saved to Downloads |
| Backup import, right passphrase | Pass: "Backup restored", nothing duplicated |
| Backup import, wrong passphrase | Pass: "Passphrase does not match", nothing imported. Found and fixed an oversized error card |
| Microphone denied | Pass: system prompt, then a clear "Microphone is off" card |
| Airplane mode | Pass: record, transcribe, summarize and tasks all worked offline |
| Delete a note | Pass: gone from list and search; recording erased (6.7 to 6.3 MB) |
| Restore after delete | Works as designed: newest change wins, so an older backup does not bring back a note deleted afterwards on the same phone |
| Restore onto a fresh install | Pass. Tested in a separate copy of the app (different app ID, installed next to the real one, removed afterwards) so no real data was touched: empty copy, "Backup restored, Added: 9", 6 notes with titles and summaries, no audio. The 9 includes 3 hidden deleted-note markers |
| First run on a real phone (fresh copy) | Welcome and model-choice screens look right; "Skip, set up later" goes straight to an empty list ("No notes yet"). Download, Retry and the microphone step were not seen |
| Screen reader information (read from the app, TalkBack not run) | Note screen and Settings well labelled; found and fixed two gaps on the list (identical "Play" labels, unnamed search field). First run, dialogs and recording panel not checked |
| Tiny vs base speech model | One sentence each: base heard "pick up", tiny did not; both heard "Sam" as "the same"; base was about 2.5x slower |

**Not tested** (needs you or a second phone): listening with TalkBack turned on
(only the information the app gives it was read; you chose to skip it), kill the
app mid-download, the first-run download itself (and with no network), restoring
onto a second physical phone (the fresh-install test used the same phone), low
storage, changing the summary model while a summary runs, editing while a
summary runs.

## Changed after the phone session

All committed on the branch (oldest first):

1. **Long titles** (`604e10d`, `3c4d125`, `6fcdc5f`): the note title was cut at
   60 characters. It now ends at the first clause (comma or semicolon), allows up
   to 140 characters on the note screen, and wraps instead of cutting at large
   fonts. The list keeps the short version.
2. **Error card** (`0b21bab`): it stretched to fill its whole dialog (seen with a
   wrong backup passphrase). Fixed, with a test that fails without the fix.
3. **Privacy policy row** (`388143e`): Settings showed the raw text
   `[PUBLIC URL]`. The row is now hidden until `kPrivacyPolicyUrl` in
   `lib/core/app_info.dart` is set.
4. **Urdu removed from the language list** (`db1f94c`, D-017): you asked for it.
   The choice is now Auto or English. A stored Urdu choice reads back as Auto.
   Right-to-left display and search stay, so your existing Urdu note still shows.
   README, store listing, release notes, case study and changelog say English only.
5. **Delete dialog wording** (`550ea68`): it now says importing a backup on this
   phone will not bring the deleted note back.
6. **Screen reader labels** (`e71d57f`): every list row announced just "Play", and
   the search field had an empty accessible name (a hint alone is not exposed as
   a label, checked with a throwaway test). Rows now say "Play recording:
   <title>" and the field is named "Search notes". Test added.

## What was built (overnight)

| Area | What you get |
|---|---|
| Design | teal and cream identity, light and dark; icon is a cream mic above text lines on teal |
| Notes list | card rows, search field in the list, readable titles and friendly dates, empty and no-result states, recording panel |
| Note screen | summary, tick-off tasks, transcript cards; edit transcript, edit title, copy and share, delete that really erases, delete a recording but keep the text |
| First run | privacy welcome, model choice (Better 1.5B or Quick 0.5B), download with progress, Cancel, Retry and Skip, microphone explanation |
| Settings | appearance, summary quality, language, speech model, backup, storage and models (sizes, delete a model), benchmarks, about |
| Errors | one consistent error card: offline, low storage, download failed, microphone off, no speech found, summary failed, bad backup, database failed to open |
| Quality | database upgrades v1 to v4, backup round trips, late results after edit or delete, privacy test (only the downloader touches the network); 14-fixture accuracy scorer (no numbers claimed) |
| Privacy | no analytics, accounts or new permissions; Android cloud backup turned off; secure delete on |
| Release | `v*` tag workflow that signs only if the 4 secrets exist; `docs/release/RELEASING.md`; version 0.2.0+2; `CHANGELOG.md` |
| Docs | README rewrite, `docs/case-study.md`, `docs/demo-video-script.md`, store listing, privacy policy, product docs and a decision log (D-001 to D-017) |

## Builds

All are arm64 release APKs in `build/overnight/` (gitignored), built from a clean
copy of the branch **without** `key.properties`, so they are debug-signed and can
be installed over the phone's current app with `adb install -r` (never
uninstall: it deletes your notes).

- Latest on the phone: `final-4f91404-arm64.apk` = `4f91404`, which has
  everything above including the screen reader labels (`e71d57f`). A later commit
  that only changes this document does not need a rebuild.
- The committed branch builds signed with your upload key, which Android refuses
  to install over the debug-signed app. A store release uses the upload key.

## Decisions I made for you (change any of them)

1. Teal everywhere, replacing the orange theme.
2. First run preselects the **Better** summary model (about 1.1 GB); nothing
   downloads until you tap Download; Quick is one tap away.
3. Settings are stored in a database table (schema v4), not a new package.
4. Task ticks are stored as an `[x] ` prefix in the existing tasks column.
5. Delete really erases the text and recording; only an empty tombstone remains so
   backups still carry the deletion. Because the newest change wins, a deleted
   note stays deleted when you import an older backup on the same phone.
6. Titles are derived from the summary at display time (cut at the first
   clause); typing a title overrides.
7. Android cloud backup is off, so notes never go to your Google account.
8. v1.0 is **Android only**.
9. **English only** (D-017). Urdu was removed from the language list at your
   request. Option left open: remove right-to-left handling too (not done).
10. Default speech model stays **tiny**. Base is more accurate but about 2.5x
    slower in the one test; the app lets you choose it in Settings.

## Known problems and open items

- **Speech accuracy:** the tiny model made two mistakes in one short sentence
  ("pick up" missing, "Sam" as "the same"). This is one sample, not a measured
  accuracy figure. Transcripts are editable.
- **iOS:** the simulator build cannot link because `ffmpeg_kit` (pulled in by
  `whisper_ggml`) ships only a device framework. A real iPhone build is untested.
  Dropping `ffmpeg_kit` after v1 would fix this and the Android Kotlin Gradle
  plugin warning (a future Flutter version may make that warning an error).
- **Microphone "Allow" button:** once Android stops showing its prompt, the card's
  "Allow microphone" button cannot reopen Settings. An "Open settings" button
  needs a small package. Not built.
- **Speech model has no ask-before-download** after you delete it (it downloads
  about 78 MB on the next transcription). The delete dialog says so.
- **Not built:** a Download button on "Not downloaded" model rows; the live
  recording level meter (static placeholder); task reminders (need a permission,
  excluded on purpose).
- **List rows** still end in "…" when the title does not fit on one line.
- **Strict task matching** in the accuracy scorer counts a synonym as a miss.
- **13 packages are behind**; none urgent. Upgrade `llamadart` on its own after
  checking APK size. Do not bump Flutter (CI pins 3.47.6).
- Two generated iOS files are intentionally uncommitted:
  `ios/Runner.xcworkspace/contents.xcworkspacedata` and `ios/Podfile.lock`.

## Owner-only steps (I did not touch these)

1. Back up the upload keystore and `android/key.properties` (outside the repo).
2. Add the four GitHub secrets for signed releases (commands in `RELEASING.md`).
3. Play Console account, closed-testing requirement (check current numbers).
4. **Done on 6 Dec:** the privacy policy is live at
   https://syeduzaif.github.io/voice-notes/privacy/ (contact
   syeduzaifamin@gmail.com, effective 6 December 2026), the placeholders are
   filled and `kPrivacyPolicyUrl` is set, so Settings shows the address. If the
   policy changes, update both copies: `docs/privacy-policy.md` here and
   `src/data/voiceNotesPrivacy.ts` in the portfolio repo.
5. Store assets: feature graphic, at least 2 screenshots; Data safety form.
6. A second, lower-memory phone test.
7. The stale-APK story in the case study is a marked gap (not recorded anywhere).
8. Delete the test notes and backup files if you do not want them: the two
   "Tomorrow: Call the bank..." notes were already deleted; the backups
   `restore-test` (saved as `voice-notes-2026-12-06 (1).vnbackup`),
   `voice-notes-2026-12-06.vnbackup` and `voice-notes-2026-12-05.vnbackup` are in
   the phone's Downloads. They contain your notes, encrypted with your
   passphrase.

## What to do next

1. Review the PR and merge it on GitHub if you are happy. If not, tell me what to
   change.
2. Optional: try TalkBack yourself (turn it on with the Android shortcut): is the
   search box announced as "Search notes" (the one thing the audit could not
   confirm), are the status messages read while recording, and do the task
   checkboxes say done or not done.
3. Do the other "Not tested" checks above that only you can do.
4. Pick the owner-only steps in order: policy hosting first, because it blocks the
   store listing.

## Where everything is

- Decisions and everything the team did: `docs/overnight/LOG.md` (search `REVIEW:`).
- Product: `docs/product/`. Design: `docs/design/` (61 screenshots in
  `docs/design/actual/`, mockups in `docs/design/mockups/index.html`; the
  screenshots were not regenerated after today's title and dialog changes).
  QA: `docs/qa/`. Release: `docs/release/`, `CHANGELOG.md`.
- The team: `.claude/agents/` (restart the session once for them to appear as
  agent types; they ran as general-purpose agents following these files).

## Machine note

The Mac was overloaded for hours overnight (load above 13): several test runs
stalled, one developer run hung for hours until a stuck test process was killed,
and the QA agent's full-suite run never finished. On 6 Dec the load was normal and
the full suite ran in about 2 minutes.
