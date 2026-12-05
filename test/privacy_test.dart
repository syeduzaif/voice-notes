// Feature 6 acceptance 6 and the charter's privacy line: no error path (or any
// other code) opens a network client except the model downloader, and no
// network, analytics or crash-reporting package is a dependency.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final libFiles = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))
      .toList();

  test('only the model downloader creates an HTTP client', () {
    final offenders = [
      for (final f in libFiles)
        if (!f.path.endsWith('model_downloader.dart') &&
            RegExp(
              r'HttpClient|package:http/|package:dio/|Socket\.connect|WebSocket',
            ).hasMatch(f.readAsStringSync()))
          f.path,
    ];
    expect(offenders, isEmpty);
  });

  test('no package for networking, analytics or crash reports', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final name in [
      'http',
      'dio',
      'firebase_core',
      'firebase_crashlytics',
      'firebase_analytics',
      'sentry_flutter',
      'connectivity_plus',
      'permission_handler',
      'url_launcher',
      'app_settings',
    ]) {
      expect(
        RegExp('^\\s+$name:', multiLine: true).hasMatch(pubspec),
        isFalse,
        reason: name,
      );
    }
  });

  test('the logger stays on the device', () {
    final log = File('lib/core/log.dart').readAsStringSync();
    expect(log, isNot(contains('http')));
    expect(log, isNot(contains('Socket')));
  });
}
