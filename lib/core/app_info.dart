/// Shown in Settings > About. Keep in step with `version:` in pubspec.yaml
/// (a test compares them); no package is added just to read it at runtime.
const String kAppVersion = '0.2.1';

/// The public address of the privacy policy, hosted on the portfolio site (see
/// docs/store-listing.md, "Hosting the policy"). Settings > About shows it.
/// If this is ever set to '' the row is hidden instead of showing a
/// placeholder.
const String kPrivacyPolicyUrl =
    'https://syeduzaif.github.io/voice-notes/privacy/';
