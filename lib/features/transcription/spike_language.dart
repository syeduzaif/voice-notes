/// Whisper language codes offered to the user. Urdu was offered earlier and
/// removed (see docs/product/decision-log.md, D-017): a stored "urdu" choice
/// is read back as `auto`. Whisper picks ONE language per 30 s window with
/// `auto`, so speech in another language can still come out wrong.
enum SpikeLanguage {
  auto('auto', 'Auto-detect'),
  english('en', 'English');

  const SpikeLanguage(this.code, this.label);
  final String code;
  final String label;
}
