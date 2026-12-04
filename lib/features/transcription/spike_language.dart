/// Whisper language codes offered to the user. Whisper picks ONE language per
/// 30 s window with `auto`, so mixed Urdu/English can still come out wrong.
enum SpikeLanguage {
  auto('auto', 'Auto-detect'),
  english('en', 'English'),
  urdu('ur', 'Urdu');

  const SpikeLanguage(this.code, this.label);
  final String code;
  final String label;
}
