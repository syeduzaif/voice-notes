# Play Store notes: Voice Notes

Working notes for the first Google Play release. Anything marked **verify**
depends on Google's current rules; check it in Play Console before relying on it.

## Listing text

**App name:** Voice Notes (max 30 characters)

**Short description** (max 80 characters):
> Voice notes that turn into text, summaries and tasks, on your phone.

**Full description:**

> Speak. Get text, a short summary and a task list. Everything happens on your
> phone.
>
> • Private by design. Recording, transcription and summaries run on your
>   device. No account, no ads, no analytics.
> • Works offline. After a one-time model download, no internet is needed.
> • Speech to text, best in English. Urdu is experimental and less accurate.
> • Automatic summary and task list for each note.
> • Fix mistakes: edit the transcript on the note screen.
> • Copy or share a note as plain text. You choose what to include.
> • Search across titles, transcripts, summaries and tasks.
> • Encrypted backup. Export your notes with a passphrase only you know, and
>   import them on another phone.
>
> On first launch the app explains two one-time downloads and starts them only
> when you tap Download: a speech model (about 78 MB) and a language model for
> summaries (about 1.1 GB, or a smaller 470 MB option). You can skip and the app
> asks before downloading later. Both come from Hugging Face. No note content is
> sent.

(Keep the claims to what is verified: on-device, search, encrypted backup, and
English transcription. Do **not** advertise Urdu as supported: in our spike the
default model mostly returned English for Urdu or mixed speech, and the larger
model was too slow to use (see the README results). Summary quality on short or
noisy notes is also limited, and it inherits transcription mistakes.)

**Category:** Productivity
**Tags (verify names in Console):** Productivity, Notes
**Contact email:** [CONTACT EMAIL]
**Privacy policy URL:** [PUBLIC URL] (see "Hosting the policy" below)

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

## Assets still to make

| Asset | Spec (**verify**) | Status |
|---|---|---|
| App icon | 512 x 512 PNG, plus the launcher icon in the app | **Missing. The app still uses the default Flutter logo.** |
| Feature graphic | 1024 x 500 | Missing |
| Phone screenshots | at least 2, up to 8 | Missing |
| Short promo video (optional) | YouTube link | The 2-minute demo can double as this |

Screenshots worth taking (use harmless sample text, not private notes):
1. Home list with a few notes and summaries.
2. A note with transcript, summary and tasks.
3. Search results.
4. The model chooser / language menu.
5. Backup (Save backup to file / Share / Import).

## Release checklist

Blockers (fix before submitting):

- [ ] Replace the default Flutter launcher icon.
- [ ] Hosted privacy policy URL (see below).
- [ ] Fill in the contact email and publish date in the policy.

Done:

- [x] Release signing with an upload key (kept outside the repo; **back it up**).
- [x] Delete a note (trash icon, or long-press in the list). It erases the
      text and the recording, not just hides them, and a backup made afterwards
      holds none of that text.
- [x] App label is "Voice Notes".
- [x] Android cloud backup and device transfer disabled, so the "nothing leaves
      the device" statement in the policy is true.
- [x] arm64-only release build, 65 MB APK / about 51 MB app bundle.

Account and process (**verify** all of these in Play Console):

- [ ] Play Console developer account (a one-time registration fee applies).
- [ ] New personal accounts may be required to run a closed test with a minimum
      number of testers for a minimum number of days before production access.
      Check the current numbers and start this early, because it sets the
      calendar.
- [ ] Upload the signed `.aab` (`flutter build appbundle --release`) with Play
      App Signing enabled.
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

Current build: `0.1.0` (build 1). Bump `version:` in `pubspec.yaml` for each
upload; Play rejects a repeated build number.
