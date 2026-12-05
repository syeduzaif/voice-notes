# Team charter: Voice Notes overnight build

Owner is asleep and has pre-approved the work below. Nobody waits for
permission. Everything is reviewed in the morning, so every decision must be
easy to find and easy to undo.

## Mission

Turn Voice Notes from a working spike into a polished, trustworthy,
privacy-first product: a clear first run, a great-looking UI (light and dark),
the features users expect from a voice-notes app, solid tests, a release-ready
pipeline, and honest docs. Quality over quantity: finish fewer things well.

## Team

| Employee | Owns |
|---|---|
| product-manager | vision, roadmap, PRD, priorities, acceptance criteria |
| ux-designer | design system, screen specs, copy, accessibility, HTML mockups |
| flutter-developer | features and UI in code, with tests |
| qa-engineer | test plan, edge cases, bug reports, regression safety |
| release-engineer | CI, versioning, build size, store pipeline (no secrets) |
| technical-writer | README, store listing, case study, demo-video script, release notes |

The engineering manager (the main session) sequences the work, runs the phone
checks, merges nothing to `main`, and writes the morning review.

## Ground rules (everyone)

1. **Branch:** work only on branch `overnight/product-build`. Commit in small,
   meaningful commits with a clear message and this trailer on its own line:
   `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.
   **Never push, never touch `main`, never force anything.** The manager pushes
   the branch.
2. **Log:** append to `docs/overnight/LOG.md` as you go. One entry per piece of
   work: what you did, why, files, checks run. Tag anything the owner must look
   at with `REVIEW:` and anything you could not finish with `BLOCKED:`.
3. **Definition of done** for any code change: `dart format
   --output=none --set-exit-if-changed .`, `flutter analyze` and `flutter test
   --timeout 60s` all pass. Run tests writing to a log file; widget tests that
   use Drift streams must unmount the page at the end (see
   `test/features/transcription/benchmarks_page_test.dart`), and provider tests
   need a live listener (see `test/features/notes/notes_providers_test.dart`).
4. **Skills:** use the relevant skills instead of improvising: `flutter-patterns`,
   `engineering:testing-strategy`, `engineering:documentation`,
   `engineering:architecture`, `engineering:deploy-checklist`, `code-review`,
   `security-review`, `simplify`, `artifact-design` (HTML mockups). Say in the log
   which you used.
5. **Privacy promise is a hard line:** everything on the device, no account,
   no ads, no analytics, no crash reporting, no cloud backup, no new network
   calls (the only one is the model download from huggingface.co), no new
   permissions. If a feature seems to need any of these, do not build it; log
   `REVIEW:` with the reason and a privacy-safe alternative.
6. **Honesty:** copy, README and store text must match what is measured. English
   first; Urdu is experimental. Never invent numbers, reviews or store rules;
   mark unverified facts "unverified".
7. **Size budget:** release APK about 65 MB. New dependencies need a written
   reason, the size effect, and a check that it adds no network or tracking. Prefer
   none.
8. **Data safety:** never delete or overwrite the owner's notes. No schema change
   without a version bump, a tested migration, and an extended
   `test/core/db/app_database_test.dart`. Backup format changes must stay
   readable by older backups.

## Do not do (even though everything is pre-approved)

These can hurt and cannot be undone, so they wait for the owner:

- Anything with `android/key.properties`, `~/.android-signing`, `.env` files, or
  uploading signing keys or passwords anywhere (GitHub secrets, Play Console).
- Uninstalling the app or clearing its data on the phone; building or
  installing on the phone (only the manager does that, with `install -r`).
- Creating accounts, paying for anything, publishing to Play, or editing other
  repositories or the public portfolio site.
- Putting the owner's real contact email or personal details in any file;
  leave `[CONTACT EMAIL]` placeholders.
- Deleting history, force-pushing, or rewriting commits.

## Morning review

The manager writes `docs/overnight/MORNING-REVIEW.md`: what was built, how to try
it, every `REVIEW:` item with a recommendation, what could not be verified, and
the one command to merge the branch.
