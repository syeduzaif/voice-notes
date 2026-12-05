# Release notes draft: 0.2.0

Text for the changelog and store "What's new". The release engineer owns the
changelog file and the version bump (the app currently reports 0.1.0 in
pubspec and `lib/core/app_info.dart`). Everything below exists in the code on
this branch at the time of writing.

## Voice Notes 0.2.0

A new look, and a lot more you can do with a note. Everything still happens on
your phone: no account, no ads, no analytics.

**New**
- A new design in teal and cream, with light and dark themes. Choose System,
  Light or Dark in Settings.
- A first-run guide that explains the privacy promise, shows the size of each
  download before you tap, shows progress with Cancel and Retry, and explains
  why the microphone is needed. You can skip it.
- Settings: appearance, summary quality (Quick or Better), language, speech
  model, backup, benchmarks and About.
- Rename a note. Clear the name to go back to the automatic title.
- Tick off tasks. Tasks show how many are done.
- Edit the transcript. If a summary was made from the old text, the app says so
  and offers "Summarize again" instead of redoing it for you.
- Copy or share a note as plain text and choose which parts to include
  (summary, tasks, transcript). Done tasks are marked.
- Delete a note for real: its text and recording are erased.
- Search across titles, transcripts, summaries and tasks.
- Save an encrypted backup to a file and import it on another phone. Newer
  edits and deletes win.

**Better**
- Notes get readable titles and friendly dates.
- Clearer states while a note is transcribing or if something fails, with a
  retry.
- The app no longer takes part in Android's automatic cloud backup, so your
  notes are not copied to your Google account.
- Smaller download: the app is about 65 MB.

**Good to know**
- English only. Other languages are not supported.
- The better summary model is a 1.1 GB download. The Quick model is 469 MB.
  Nothing downloads until you tap Download.
- A forgotten backup passphrase cannot be recovered.
- Android only for now.

Contact: syeduzaifamin@gmail.com
