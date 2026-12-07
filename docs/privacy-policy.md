# Voice Notes: Privacy Policy

**Effective date:** 7 December 2026
**Developer:** AL Saddat
**Contact:** syeduzaifamin@gmail.com

Voice Notes records your voice, turns it into text, and writes a short summary
and task list. All of that happens **on your phone**. This policy explains what
the app stores, what it sends over the internet (very little), and what you
control.

## The short version

- Your recordings, transcripts, summaries and tasks stay on your phone.
- The app has no account, no ads, no analytics and no crash reporting.
- The only internet use is a one-time download of speech and language models.
  No note content is sent in those requests.
- I do not receive, see or store any of your data.

## What the app stores on your phone

| Data | Why | Where |
|---|---|---|
| Voice recordings | So you can play a note back, and so a note can be transcribed after it is recorded | The app's private storage |
| Transcripts (including your corrections), summaries, tasks and titles | The notes themselves, and search | A database in the app's private storage |
| Speech and language model files | To transcribe and summarize on the device | The app's private storage |
| Timing records (how long a transcription or summary took) | Shown on the Benchmarks screen so you can see how fast your phone is | The same database |

Other apps cannot read this storage. Uninstalling the app, or clearing its
storage in Android settings, deletes all of it.

The app does not take part in Android's automatic cloud backup or device-to-device
transfer, so your notes are not copied to your Google account behind your back.

## Microphone

The app asks for microphone permission so it can record. It records only while
you have pressed **Record**, and it stops when you press **Stop**. Recordings are
saved only on your phone.

## What goes over the internet

The first time you open the app, it explains the two models it needs: a speech
model (Whisper) and a language model (Qwen) for summaries. Nothing downloads
until you tap **Download**. If you skip that step, the speech model
(about 74 MB) is fetched automatically the first time a note is transcribed, and
the language model is fetched the first time you ask for a summary. The app asks
you before it downloads the language model. These files come from
**huggingface.co**.

- The requests contain no recordings, transcripts, notes or personal details.
- Like any website, Hugging Face can see the IP address that makes the request.
  Their handling of that is described in the Hugging Face privacy policy.
- After the models are on your phone, transcribing and summarizing work with no
  internet connection.

The app makes no other network requests.

## Backups you choose to make

**Export** creates a file that holds your notes, encrypted with a passphrase
that you choose (AES-256-GCM, with the key derived from your passphrase using
Argon2id). The passphrase is never stored or sent anywhere.

- Without the passphrase, the file cannot be opened by you, by me, or by anyone
  else. If you forget it, it cannot be recovered.
- Recordings (audio) are not included in backups, only text.
- You decide where the file goes (Files, Drive, another phone). Once you share
  it, the place you choose handles the file under its own terms.

**Import** reads a backup file you pick and merges it into your notes.

## Sharing

I do not sell, rent or share your data. I do not have it.

The app has **Copy** and **Share** buttons on a note. They are your actions:
you choose which parts of the note to include (summary, tasks, transcript), and
the text goes to the clipboard or to the app you pick in Android's share menu.
The app itself sends nothing over the internet when you do this. Once you hand
text to another app, that app's own terms apply. Anything you copy stays on the
clipboard until something replaces it, and other apps may be able to read it.

## Deleting your data

To delete one note, open it and tap the trash icon, or long-press it in the
list. The text and the recording are erased from your phone. To delete
everything, uninstall the app, or open Android Settings, then Apps, then Voice
Notes, then Storage, and choose **Clear storage**. This deletes recordings, notes, models
and settings from the phone. Backup files you exported are separate files and
stay where you saved them until you delete them.

## Children

The app is not directed to children under 13 and does not knowingly collect
anything from anyone.

## Changes to this policy

If the app changes in a way that affects your privacy, I will update this page
and the effective date before that version is released.

## Contact

Questions about this policy: syeduzaifamin@gmail.com
