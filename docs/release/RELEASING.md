# Releasing Voice Notes

For the owner. Audience: you, with the repo checked out and the `gh` CLI signed
in. No secret value appears in this file; use your own.

What exists: `.github/workflows/release.yml` runs on a `v*` tag, checks the tag
against `pubspec.yaml`, runs format, analyze and tests, then builds an app bundle
(`.aab`) and an APK and uploads them as workflow artifacts. It creates no GitHub
release and publishes nothing to Google Play. Uploading to Play is manual.

## 1. One-time: add the signing secrets

The upload keystore lives outside the repo (`~/.android-signing`, referenced from
`android/key.properties`, which is git-ignored). Back it up first (section 5).

```sh
# From the repo root. Replace the placeholders; do not paste values into chat or commits.
base64 < /path/to/upload-keystore.jks | tr -d '\n' | gh secret set ANDROID_KEYSTORE_BASE64
gh secret set ANDROID_KEYSTORE_PASSWORD   # prompts; paste the store password
gh secret set ANDROID_KEY_ALIAS           # prompts; paste the key alias
gh secret set ANDROID_KEY_PASSWORD        # prompts; paste the key password
gh secret list                            # confirm the four names exist
```

Add `-R <owner>/<repo>` if you run from outside the checkout. All four must exist;
if any is missing the workflow builds with the debug key and says so loudly
("NOT store-ready" in the run summary, a warning annotation, and the artifact
name `...-DEBUG-SIGNED-not-store-ready`). Google Play rejects debug-signed bundles.

## 2. Cut a release

1. Pick the version, e.g. `0.3.0`, and a build number one higher than the last
   upload (Play rejects a repeated build number).
2. Edit **both** places together (a test, `test/core/app_info_test.dart`, fails if
   they differ):
   - `pubspec.yaml`: `version: 0.3.0+3`
   - `lib/core/app_info.dart`: `const String kAppVersion = '0.3.0';`
3. Move the `[Unreleased]` notes in `CHANGELOG.md` under a new heading. Claim only
   what shipped.
4. Check locally (log to a file; the machine can be slow):
   ```sh
   dart format --output=none --set-exit-if-changed .
   flutter analyze
   flutter test --timeout 60s
   ```
5. Commit, then tag and push the tag. The tag must equal the pubspec version
   with a `v` prefix, or the workflow stops at its first step.
   ```sh
   git commit -am "Release 0.3.0"
   git tag v0.3.0
   git push origin main        # or your release branch
   git push origin v0.3.0
   ```
6. Watch the run (`gh run watch`), then download the artifact
   (`gh run download <run-id>`).

To rebuild a bad tag, delete it first (`git push origin :refs/tags/v0.3.0`,
`git tag -d v0.3.0`) and bump the build number instead if anything was uploaded.

## 3. Check before upload

- [ ] The run is green and the artifact name ends `-signed`, not `DEBUG-SIGNED`.
- [ ] Optional signature check: `keytool -printcert -jarfile app-release.aab`
      shows your upload certificate, not "Android Debug".
- [ ] Bundle is about 51 MB and the APK about 65 MB (arm64 only). A jump of more
      than a few MB means a dependency changed; find out why.
- [ ] Install the signed APK with `adb install -r` on a real phone over the
      current version (never uninstall: it would delete notes). Open an existing
      note, record, transcribe, summarize, back up.
- [ ] Walk the manual checklist in `docs/qa/test-plan.md` (migration from the
      installed database, TalkBack, 200% font, first run on a clean install,
      airplane mode). These have never been run on hardware.
- [ ] `docs/store-listing.md` text still matches the app; privacy policy URL and
      contact email are filled in.
- [ ] Rollback plan: keep the previous signed `.aab`. Play cannot downgrade a
      build number, so a fix is always a new, higher build.

## 4. Owner-only steps (not done, cannot be done by the pipeline)

1. Create a Google Play developer account (one-time fee; **verify** current terms).
2. Closed testing: new personal accounts may need a closed test with a minimum
   number of testers for a minimum number of days before production access.
   **Verify** the current numbers in Play Console and start early; it sets the
   calendar.
3. The privacy policy is hosted on the portfolio site (https://syeduzaif.github.io/voice-notes/privacy/); the address is in
   the store listing and in `kPrivacyPolicyUrl` (Settings > About). If the policy
   text changes, change both copies (`docs/privacy-policy.md` here and
   `src/data/voiceNotesPrivacy.ts` in the portfolio repo) and the effective date.
4. The contact email and effective date are already in the policy and the
   listing; check them again before submitting.
5. Add the four GitHub secrets (section 1). Enable Play App Signing when you
   create the app and upload the `.aab`.
6. Make the store assets: 512 px icon, 1024x500 feature graphic, at least two
   phone screenshots (sample text only).
7. Fill the Data safety form and content rating (drafts in `docs/store-listing.md`).
8. Test on at least one more phone, ideally low-memory.
9. Back up the upload keystore and its passwords (section 5).

## 5. Back up the keystore

Losing the upload key means a support request to Google to reset it; losing the
passwords makes the key unusable. Copy the `.jks` file and the passwords (in a
password manager, not in the repo) to at least two places, for example an
encrypted drive and an offline copy. Never commit them, never paste them into chat
or logs, and never put `key.properties` anywhere but `android/` (git-ignored).
Local release builds read `android/key.properties`; CI writes its own copy at
build time and deletes it after the build.
