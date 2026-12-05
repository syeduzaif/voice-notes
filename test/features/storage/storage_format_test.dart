import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/storage/storage_format.dart';

void main() {
  test('formats bytes, KB, MB and GB', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(512), '512 B');
    expect(formatBytes(1024), '1 KB');
    expect(formatBytes(380 * 1024), '380 KB');
    expect(formatBytes(3984588), '3.8 MB');
    expect(formatBytes(84 * 1024 * 1024), '84 MB');
    expect(formatBytes(491400032), '469 MB');
    expect(formatBytes(1117320736), '1.0 GB');
    expect(formatBytes(3 * 1024 * 1024 * 1024), '3.0 GB');
  });

  test('never shows 1024 MB or a negative size', () {
    expect(formatBytes(1024 * 1024 * 1024 - 1), '1.0 GB');
    expect(formatBytes(-5), '0 B');
  });
}
