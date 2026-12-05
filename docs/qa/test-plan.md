# QA test plan (pass 1)

Scope: features shipped so far on `overnight/product-build` (a664d1e). Types:
U = unit, D = database (in-memory Drift), W = widget, I = integration with a
local loopback HTTP server, M = manual on a phone. Existing tests are listed by
folder; new QA tests are in `test/qa/`.

## Features

| Feature | What to test | Type | Expected |
|---|---|---|---|
| Edit transcript | Save a change; empty or whitespace-only; exactly 50,000 chars and 50,001; CRLF; Urdu and mixed text; stale `expected`; edit of a deleted note; no-op edit | D, W | Saved text is trimmed and `\n`-normalized; empty and too-long refused; stale and deleted refused; no-op leaves `updatedAt` alone; search index follows (`test/qa/edit_rules_test.dart`, `test/features/notes/`) |
| Edit vs late machine results | Transcription or summary finishing after edit or delete | D, U | User text never replaced; deleted note gets nothing; summary of an old transcript is dropped (`test/qa/late_results_test.dart`). Known gap: QA-001 |
| Copy / share | Choose parts; empty parts; huge text; Urdu | U, W | Plain text of only the chosen parts; no network (`note_share_test`) |
| Derived titles, friendly dates | Empty transcript, long first line, Urdu first line, today / yesterday / old dates, midnight and time-zone edges | U | Stable, never empty title; correct label |
| Delete with erase | Delete then check title, transcript, summary, tasks, audio path, timing rows, search index; audio file removed; delete twice; delete during transcription or summary | D | Tombstone only; audio path returned once; FTS cannot find old text. Gap: QA-001, QA-004 |
| Theme | Light and dark contrast, 48 dp targets, text scale | U, W, M | Passes WCAG numbers in `app_theme_test`; M for real screens |
| Notes list / note screen / recording panel | Empty state, long titles, RTL alignment, 200% font, search, busy states | W, M | No overflow; RTL text aligned right; actions reachable |
| Settings (table, v4) | Defaults; unknown stored values fall back; write failure; choice before load; settings survive restart | D, U | Defaults used for bad values; UI updates immediately; stored row written |
| Schema v4 migration | v1, v2, v3 to v4 with notes (including soft-deleted), sync ids, FTS; reopen v4 | D | No note lost, sync ids unchanged, empty AppSettings table (`app_database_test`) |
| Backups and settings | Export contains notes only; import does not touch settings or `firstRunDone`; round trip with Urdu; wrong passphrase writes nothing | D, U | No setting keys in the plaintext; merge unchanged (`test/qa/first_run_flag_test.dart`, `backup_service_test`) |
| First-run flag | Fresh DB; only soft-deleted notes; flag set; v3 upgrade with notes; DB read error | D, W | Fresh: shown. Any note row or flag: never shown. Error: skipped, app still opens |
| First-run flow | Welcome, choice, download, mic step; skip at each step; retry only failed file; cancel then restart; double tap; back button | W, U | State machine as in `first_run_*_test`; nothing downloads before the tap |
| ModelDownloader | Success; stale `.part` replaced; wrong-size existing file re-downloaded; wrong Content-Length; 404/500; stall timeout; cancel when stalled; cancel before start; disk error | I | Never a half file at the destination; no `.part` left; failure kinds as classified (`test/qa/downloader_edge_test.dart`, `model_downloader_test`) |
| Privacy and permissions | No new `INTERNET` use except huggingface; no new permission; policy and store text vs code | review | See bugs.md QA-003; manifest unchanged by the diff |

## Manual checklist for the owner (real phone only)

Do these on the phone; none can be proven by the test suite.

1. Fresh install: first run shows welcome, choice, download with progress;
   finishing lands on the notes list; a second launch goes straight to the list.
2. Upgrade over the real installed v3 database (`install -r`, no uninstall): all
   notes, summaries, search and audio still there; first run does NOT appear.
   Take a backup export before upgrading.
3. Backup after the v4 upgrade: export, then import on a second install or after
   deleting a test note; theme and model choices must not change.
4. Airplane mode: first-run download shows the network message and Retry; after
   the models are present, recording, transcribing and summarizing work offline.
5. Kill the app mid-download, relaunch: first run again (fresh) or the list
   (returning); starting the download again finishes; check storage for a
   leftover `.part` (QA-006).
6. Microphone denied (and "don't ask again"): rationale, Continue, record shows a
   clear message, no crash.
7. TalkBack: first run, notes list, note screen, edit field and Save, delete
   dialog, progress bar announcements.
8. 200% font and largest display size: no clipped buttons on any screen.
9. Urdu text: record Urdu (experimental), edit it, copy and share it, search for
   it; right-to-left alignment, cursor and selection behave.
10. Dark mode: system default, then Appearance override; no light flash at
    launch.
11. Delete a note with audio: gone from list, search and Benchmarks; audio file
    gone.
12. Edit while a summary is running, and delete while transcribing.
13. Low storage during download: storage message, no crash.
14. Change the summary model in Settings while a summary is running (QA-007).
