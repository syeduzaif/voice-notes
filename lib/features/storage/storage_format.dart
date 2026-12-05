/// "512 B", "380 KB", "3.8 MB", "84 MB", "1.0 GB". Binary units, so the
/// figures match the download sizes shown elsewhere in the app.
String formatBytes(int bytes) {
  const kb = 1024;
  const mb = 1024 * kb;
  const gb = 1024 * mb;
  if (bytes < 0) bytes = 0;
  if (bytes < kb) return '$bytes B';
  if (bytes < mb) return '${(bytes / kb).round()} KB';
  if (bytes < gb) {
    final v = bytes / mb;
    // Rounding can reach 1024: show it as GB instead.
    if (v.round() >= 1024) return '1.0 GB';
    return v < 10 ? '${v.toStringAsFixed(1)} MB' : '${v.round()} MB';
  }
  return '${(bytes / gb).toStringAsFixed(1)} GB';
}
