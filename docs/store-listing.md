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

## Data safety form: submitted answers

**Submitted on 7 Dec 2026** with "does not collect or share any required user data"
(the Console preview reads "No data collection declared" and "No data shared
with third parties"). The table below is the reasoning. The app handles all note
data on the device only.

| Question | Draft answer | Note |
|---|---|---|
| Does the app collect or share any required user data types? | **No** | Data processed only on the device is not "collected" under Google's definition (**verify**). |
| Is all user data encrypted in transit? | Yes / not applicable | The only network use is HTTPS model downloads. |
| Can users request that their data is deleted? | No data is collected. Uninstall or clear storage removes everything. | Matches the policy text. |
| Ads | None | |
| Account required | None | |

**Judgment call, made on 7 Dec 2026 (owner approved):** model downloads send the
phone's IP address to huggingface.co (a third party). Google's form asks about
data sent off the device. The answer given treats an IP address in an ordinary
file download as not user data the app collects, and the privacy policy says
what Hugging Face can see. If Play review disagrees, change the answer to
"IP address, for app functionality, not shared, optional" and republish.

## Permissions (justification text)

- `RECORD_AUDIO`: the core feature. Recording happens only while the user presses
  Record.
- `INTERNET`: downloads the on-device speech and language models. No note
  content is sent.

No location, contacts, storage, camera or notification permissions.

## Content rating and audience (submitted 7 Dec 2026)

- Content rating: category "All Other App Types", contact email
  [studio email] (the Console account's own email, shared with rating
  authorities). Answers: no content in the package; no user-to-user exchange (the
  Share button only hands text to another app); **Yes** to "content not in the
  initial download", because the summaries are AI-generated text (an honest
  reading of the question; it did not raise the rating); No to violence,
  sexuality, language, drugs, age-restricted products, location sharing, digital
  purchases, cash rewards, web browsing, and news or education.
  Result: Everyone (ESRB), PEGI 3, USK all ages, Brazil all ages, 3+ elsewhere.
- Target audience: 18 and over only. The optional "restrict minors" setting was
  left off.
- Sign in details (app access): No part of the app is restricted, so no test
  credentials are needed.
- Ads: none. Advertising ID: not used. Government app: no. Financial features:
  none. Health features: none.
- Privacy policy URL: https://syeduzaif.github.io/voice-notes/privacy/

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
- [x] Contact email (syeduzaifamin@gmail.com, the one on the portfolio site) is in the
      policy. The policy names AL Saddat as the developer and is effective
      7 December 2026; it was corrected the same day (the speech model downloads
      without asking). Update the date if the policy changes again.
- [x] Signed bundle built locally with the upload key:
      `build/release/voice-notes-0.2.0-build2.aab` (52 MB, gitignored). Adding the
      four GitHub secrets is still optional, for the tag-triggered release workflow.
- [x] Feature graphic, store icon, phone screenshots: made (see "Store graphics"). Upload them in the Console.
- [x] Manual phone checklist walked on 6 Dec 2026 (see the morning review for
      results). Not done: listening with TalkBack, restoring onto a second phone,
      a lower-memory phone.

Account and process (**verify** all of these in Play Console):

- [x] Play Console developer account: exists (AL Saddat, a Personal account).
- [ ] New personal accounts may be required to run a closed test with a minimum
      number of testers for a minimum number of days before production access.
      Check the current numbers and start this early, because it sets the
      calendar.
- [x] Signed `.aab` uploaded to Internal testing on 7 Dec 2026 (see "Play Console
      status"). Still to do: closed test, then production access.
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

## Play Console status (7 Dec 2026)

Account: AL Saddat (Personal), logged in as [studio email]. App: Voice
Notes, package `com.syeduzaif.voice_notes_local`, app ID [app id],
free, English (US). The build is **live on the Internal testing track only**
(testers only). Nothing is sent for review and nothing is public.

Done in the Console:

- App created. The package name is now reserved on this account for good.
- Default store listing: name, short and full description, icon, feature
  graphic, 6 of 8 phone screenshots (4 and 5 are in swapped order; a drag
  reorders them). All eight images are **labeled as made with AI** (owner's
  choice in the AI asset declaration).
- All ten App content declarations (see "Content rating and audience" and the
  Data safety section above).
- **Internal testing release published (7 Dec 2026, 7:55 PM):** release "2 (0.2.0)",
  version code 2, from `build/release/voice-notes-0.2.0-build2.aab` (built from
  commit `08989c7`; no app code has changed since). Google reads it as Android
  24 and up, target SDK 36, arm64-v8a only, 28.6 MB download for a new install.
  Release notes (en-US) are the "What's new" text above.
  - The 52 MB file was too big for the browser upload tool. It was uploaded by
    serving the file from a temporary web server on 127.0.0.1 (stopped
    afterwards) that the Console tab fetched, after the owner allowed Chrome's
    local-network prompt. Repeat that, or just drag the file in, for the next
    build.
  - Testers: an email list named "Me" with `[studio email]`, selected for
    this track. The list is account-wide (Play lists are shared by all apps in the
    account). Two older lists in the account, "family2.0" and "friendsfamily", are
    **not** selected, so nobody else has access.
  - Join link for testers (sign in to Play as the tester account, accept the
    invitation, install): https://play.google.com/apps/internaltest/[track id]
- Left at the default: "automatic protection" (Google adds an installer check, so
  people who get the app outside Play are prompted to get it from Play; this
  also affects the GitHub APK builds). It is a security setting, so it was not
  turned off. The owner can turn it off in the Console.

Still to do (owner, in the Console):

1. Install the internal build from the join link on the phone and walk through it
   (first run, record, transcribe, summary). Report anything wrong before the
   closed test.
2. Store settings: app category (Productivity) and the public contact email.
3. Declare trader status (due February 2027). It is a legal declaration about
   the developer.
4. The closed test the dashboard says is required before production access
   (check the current tester and day counts in the Console). Promote the same
   release from Internal testing to Closed testing, or make a new one.
5. Send for review in Publishing overview, when ready, and apply for production
   access.
6. Every later upload needs a higher version code: bump `version:` in
   `pubspec.yaml` and `kAppVersion` together (Play rejects a repeated number).
