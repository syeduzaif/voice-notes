# Voice Notes: roadmap

Order is by user value, then effort, then risk to data. Build detail is in
`prd-v1.md` ("Build order"). Backlog status is in `backlog.md`.

## Now (v1.0, finish in this order)

| # | Item | Why here |
|---|---|---|
| 1 | Visual redesign foundation: theme, dark mode, notes list, note screen, empty states | The designer specifies it next; every later screen builds on the theme. First impression is the biggest gap. |
| 2 | Settings store and settings screen | Needed by onboarding (remembers the model choice) and dark mode choice. One schema change (v4), done once. |
| 3 | First run with model choice and download progress | The biggest drop-off risk: a silent 78 MB to 1.1 GB download. |
| 4 | Edit note title | Small, rounds out the list; reuses transcript edit rules. |
| 5 | Tick-off tasks | Core promise of "task list"; no schema change. |
| 6 | Error and offline states | Trust: failures must be explained and recoverable. |
| 7 | Storage and model management | Users with a 1.1 GB model need a way to free space. |
| 8 | Fixed accuracy test set | Lets README and store text quote measured numbers. |

## Next (after v1.0 ships)

- Persistent "summary out of date" flag (v4 or v5 column; only if users miss the
  on-screen prompt).
- Restore original transcript (column; pair with accuracy work).
- Export as Markdown or text file.
- Release-build measurements: timings, memory, battery.

## Later

- iOS build, quick-record widget or shortcut, tags or folders, localization
  and 24-hour time, Urdu only with a measured, usable model.

## Owner-led (not for developers)

Public privacy policy URL, screenshots, store listing, icon vs theme seed,
case study, demo video.
