# Play Store notes: Voice Notes

Working notes for the first Google Play release. Anything marked **verify**
depends on Google's current rules; check it in Play Console before relying on it.

## Listing text

**App name:** Voice Notes (max 30 characters)

**Short description** (max 80 characters, this one is 69):

> Speak a note. Get text, a summary and tasks, privately on your phone.

**Full description** (max 4000 characters, this one is 1671):

> Speak a note. Voice Notes turns it into text, a short summary and a task list, all on your phone.
>
> Private by design
> • Recording, transcription and summaries run on your device. Your notes are not sent anywhere.
> • No account, no ads, no analytics, no tracking.
> • After a one-time download of the models, it works with no internet connection.
>
> What you can do
> • Record a note and get the text, a short summary and a task list.
> • Tick off tasks as you finish them.
> • Edit the transcript to fix mistakes, then summarize again.
> • Rename a note, or let the app title it from its summary.
> • Search across titles, transcripts, summaries and tasks.
> • Copy or share a note as plain text, and choose which parts to include.
> • Save an encrypted backup with a passphrase that only you know, and import it on another phone.
> • Delete a note for real: its text and recording are erased from your phone.
> • Light and dark themes.
>
> Good to know
> • Built for English. Other languages are not supported.
> • Two one-time downloads from Hugging Face (huggingface.co) make this work: a speech model (about 74 MB) and a summary model (about 1.1 GB for better summaries, or about 470 MB for faster ones). The setup screen shows the sizes and starts nothing until you tap Download. If you skip setup, the speech model downloads the first time a note is transcribed, and the app asks before it downloads the summary model. No note content is ever sent.
> • Transcripts and summaries are made by small models running on your phone, so they can contain mistakes. You can edit the text.
> • A forgotten backup passphrase cannot be recovered.
>
> Privacy policy: https://syeduzaif.github.io/voice-notes/privacy/

**What's new, first release** (max 500 characters, this one is 207):

> First release. Record a note and get text, a short summary and a task list, all on your phone. No account, no ads, no analytics. Edit transcripts, tick off tasks, search, share, and save an encrypted backup.

Rules this text follows (check them again if you edit it):

- Every claim is verified in the code or on the phone: on-device processing,
  search, editing, encrypted backup, real delete, light and dark themes.
- No other language is advertised. Urdu was removed (D-017).
- It says the speech model downloads by itself if setup is skipped, and that the
  summary model asks first. This is what the code does today (the speech model
  has no ask-before-download, see the open items in the morning review). If an
  ask-before-download is built for the speech model, update this text and the
  privacy policy together.
- No "best", "free", ranking or price claims, and no ALL CAPS headings (Play's
  metadata policy discourages them). The app is free, but that is set in the
  Console, not in the text.
- Size numbers match the first-run screen (74 MB, about 1.1 GB, about 470 MB).
- The summary can contain mistakes because small models make it; the text says
  so.

**Category:** Productivity
**Tags (verify names in Console):** Productivity, Notes
**Contact email:** syeduzaifamin@gmail.com (also shown in the privacy policy; the Console also asks for a developer contact email under the account)
**Privacy policy URL:** https://syeduzaif.github.io/voice-notes/privacy/ (live since 6 Dec 2026; see "Hosting the policy" below)

## Data safety form: draft answers

The app handles all note data on the device only.

| Question | Draft answer | Note |
|---|---|---|
| Does the app collect or share any required user data types? | **No** | Data processed only on the device is not "collected" under Google's definition (**verify**). |
| Is all user data encrypted in transit? | Yes / not applicable | The only network use is HTTPS model downloads. |
| Can users request that their data is deleted? | No data is collected. Uninstall or clear storage removes everything. | Matches the policy text. |
| Ads | None | |
| Account required | None | |

**Open question to decide before submitting:** model downloads send the phone's
IP address to huggingface.co (a third party). Google's form asks about data
sent off the device. My reading is that an IP address in an ordinary file
download is not user data the app collects, but this is a judgment call.
**Verify** against Google's current Data safety guidance, and if in doubt,
declare "IP address, for app functionality, not shared, optional".

## Permissions (justification text)

- `RECORD_AUDIO`: the core feature. Recording happens only while the user presses
  Record.
- `INTERNET`: downloads the on-device speech and language models. No note
  content is sent.

No location, contacts, storage, camera or notification permissions.

## Content rating and audience

- Questionnaire: no violence, no sexual content, no user-generated content shared
  between users, no location sharing, no purchases. Expected rating: Everyone.
- Target audience: 18+ is the simplest choice (avoids the Families policy).
- App access: no login needed, so no test credentials are required.

## Store graphics

All are in `docs/store/` and built by `tools/make_store_graphics.py` from screens
rendered by the real widgets with sample data (no private notes, no errors, no
other languages). Rebuild them when the UI changes.

| Asset | Spec (**verify** in Console) | File |
|---|---|---|
| App icon | 512 x 512 PNG | `docs/store/ic_launcher_512.png` |
| Feature graphic | 1024 x 500 PNG/JPEG, no transparency | `docs/store/feature-graphic-1024x500.png` |
| Phone screenshots | 2 to 8, PNG/JPEG, each side 320 to 3840 px, longest side at most 2x the shortest | `docs/store/screenshots/phone-1.png` to `phone-6.png` (1080 x 2100) |
| Short promo video (optional) | YouTube link | The 2-minute demo can double as this |

The six screenshots, in order: recording, note with summary and tasks, search
across notes, copy or share, the privacy welcome screen, dark theme. Seven-inch
and ten-inch tablet screenshots are optional and not made.

## Release checklist

Full procedure and owner steps: `docs/release/RELEASING.md`.

Done:

- [x] Launcher icon replaced (cream microphone on deep teal). The 512 x 512 store
      icon is still to be exported.
- [x] Release signing with an upload key, set up locally (kept outside the repo;
      **back it up**). The release workflow signs only if the four GitHub
      secrets exist; none have been added yet.
- [x] Release workflow on `v*` tags (`.github/workflows/release.yml`): format,
      analyze, tests, `.aab` and APK as artifacts. Not yet run (needs a pushed tag).
- [x] Delete a note (trash icon, or long-press in the list). It erases the
      text and the recording, not just hides them, and a backup made afterwards
      holds none of that text.
- [x] App label is "Voice Notes".
- [x] Android cloud backup and device transfer disabled, so the "nothing leaves
      the device" statement in the policy is true.
- [x] arm64-only release build, 65 MB APK / about 51 MB app bundle (measured on
      0.1.0; re-measure for 0.2.0, **unverified**).
- [x] Version 0.2.0+2 and `CHANGELOG.md`.

Blockers (owner, before submitting):

- [x] Hosted privacy policy URL: https://syeduzaif.github.io/voice-notes/privacy/ (portfolio site, live since 6 Dec 2026).
      `kPrivacyPolicyUrl` in `lib/core/app_info.dart` is set, so Settings shows it.
- [x] Contact email (syeduzaifamin@gmail.com, the one on the portfolio site) and effective date
      (6 December 2026) are in the policy. Update the date if the policy changes.
- [ ] Add the four signing secrets to GitHub, or upload a locally signed bundle.
- [x] Feature graphic, store icon, phone screenshots: made (see "Store graphics"). Upload them in the Console.
- [ ] Walk the manual phone checklist in `docs/qa/test-plan.md` (never run on
      hardware: v3 to v4 migration, first run, TalkBack, large font).

Account and process (**verify** all of these in Play Console):

- [ ] Play Console developer account (a one-time registration fee applies).
- [ ] New personal accounts may be required to run a closed test with a minimum
      number of testers for a minimum number of days before production access.
      Check the current numbers and start this early, because it sets the
      calendar.
- [ ] Upload the signed `.aab` (from the release workflow or
      `flutter build appbundle --release`) with Play App Signing enabled.
- [ ] Target API level meets Play's current requirement.
- [ ] Test on at least one more phone than the Motorola Edge 2024, ideally a
      lower-memory one (the 1.5B summary model needs about 1.1 GB of storage
      and a few hundred MB of RAM; not yet measured on a low-end phone).

## Hosting the policy

Play requires a public URL, and the repo is private. Options:

1. A page on the portfolio site (`/voice-notes/privacy`), served from the
   existing GitHub Pages site. Free, public, and it ties the app to the
   portfolio. Recommended.
2. A public repo or gist containing this file. Works, but looks less polished.

## Version

Current build: `0.2.0` (build 2). Bump `version:` in `pubspec.yaml` and
`kAppVersion` in `lib/core/app_info.dart` together for each upload; Play rejects
a repeated build number.
