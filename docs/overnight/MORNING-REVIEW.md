# Morning review

Written by the engineering manager. **Status: in progress, updated as work lands.**
Branch: `overnight/product-build` (nothing pushed to `main`, nothing in the cloud
until you say so). QA's separate branch: `overnight/qa` (docs and tests only).

## The short version

Overnight the team turned the spike into a much more finished app. The core of
v1.0 is built, tested and committed. It is **not** the whole plan: features 6 to
8, the release pipeline and the docs pass are not done (see "Not done"). The
phone was not connected overnight, so **nothing new has been seen on a real
screen yet**. All visual and device checks are yours (list below).

## What was built (all on `overnight/product-build`)

| Piece | Result |
|---|---|
| Team | charter, log and 6 employee agents in `.claude/agents/` |
| Product | vision, roadmap, PRD v1, decisions D-001 to D-016 in `docs/product/` |
| Design | teal design system, screen specs, accessibility, 8 HTML mockups in `docs/design/` (open `docs/design/mockups/index.html`) |
| Icon | cream mic above text lines on deep teal (all Android, iOS, Play sizes) |
| Edit, copy, share transcript | done, with guards against late results overwriting edits |
| Feature 1, redesign | `AppTheme` light and dark, notes list as cards, in-list search, recording panel, note screen with summary, tasks and transcript cards, empty states |
| Feature 2, settings | settings table (schema v4 with tested upgrade from v1, v2, v3), Settings screen (appearance, summary quality, language, speech model, backup, benchmarks, about) |
| Feature 3, first run | privacy welcome, model choice with sizes, download progress with Cancel and Retry, microphone rationale, Skip; returning users never see it |
| Bug fixes | settings could drop other stored settings, whitespace transcript edit, a dropped late summary reported as saved |
| QA pass 1 | test plan with a manual phone checklist, bugs QA-001 to QA-008 in `docs/qa/` (branch `overnight/qa`) |

Tests: **337 passing** at the last full verified run (features 1 to 3). Format and
analyze clean. Features 4 and 5 (title editing, tick-off tasks) were still in
progress when this was written.

## Decisions you may want to change (details in `docs/overnight/LOG.md`)

1. **Teal everywhere** (icon and theme). I settled this from your choice of "deep
   teal and cream". The old orange theme is gone.
2. **First-run default is the Better summary model (about 1.1 GB)**, preselected,
   nothing downloads until you tap. Quick (about 470 MB) is one tap away.
3. **Settings in a new database table (schema v4)** instead of a new package.
4. **Task ticks stored as an `[x] ` prefix** in the existing tasks column (no schema
   change; old backups import as all open).
5. **Settings About text:** "Everything stays on this device. Nothing is collected."
6. The recording level meter is a static row (the recorder exposes no amplitude).

## Things I deliberately did NOT do (they wait for you)

- No push to `main`. No signing key, secret, account, payment or Play action.
- The privacy-policy URL and contact email are still placeholders.
- No phone install or data change (the phone was not reachable).

## Not done (honest list)

- PRD features 6 to 8: shared error/offline/permission states, storage and model
  management, the fixed accuracy test set.
- QA fixes: QA-003 (privacy policy no longer matches first run) is the one that
  matters; QA-001, 002, 004 to 007 are low severity (`docs/qa/bugs.md`).
- Release workflow, README rewrite, case study, demo-video script.
- A second QA pass on the finished code.

## What to do first

1. Plug in the phone. The build from feature 1 is at
   `build/overnight/feature1-redesign-arm64.apk` (debug-signed, keeps your notes):
   `adb install -r build/overnight/feature1-redesign-arm64.apk`.
2. Run the manual checklist in `docs/qa/test-plan.md` (on `overnight/qa`).
3. Open the mockups and compare them with the app.
4. If you like it: `git checkout main && git merge overnight/product-build`.
   If not, tell me what to change; every decision above is in the log.

## Machine note

The Mac was badly overloaded overnight (load average above 13); several test and
analyze runs took 10 to 15 minutes and two stalled. One stuck test process was
killed. Results above were re-verified by the manager where stated.
