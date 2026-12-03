import 'dart:async';
import 'dart:io';

import '../../core/log.dart';

class ModelDownloadException implements Exception {
  ModelDownloadException(this.message);
  final String message;
  @override
  String toString() => 'ModelDownloadException: $message';
}

/// Downloads a model file safely: streams to `<dest>.part`, checks the byte
/// count against Content-Length, then renames. A killed or truncated download
/// therefore never leaves a half-written file at [destPath] (which the native
/// loader would reject with "failed to load model").
class ModelDownloader {
  ModelDownloader({HttpClient Function()? clientFactory})
    : _clientFactory = clientFactory ?? HttpClient.new;

  final HttpClient Function() _clientFactory;

  /// Returns [destPath] once a complete file is in place. No-op if it exists.
  Future<String> ensure(Uri uri, String destPath) async {
    final dest = File(destPath);
    if (await dest.exists() && await dest.length() > 0) return destPath;

    final part = File('$destPath.part');
    await dest.parent.create(recursive: true);
    if (await part.exists()) await part.delete();

    final client = _clientFactory();
    try {
      logd('model', 'downloading $uri');
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw ModelDownloadException('HTTP ${response.statusCode} for $uri');
      }
      final expected = response.contentLength; // -1 when unknown
      final sink = part.openWrite();
      var written = 0;
      var nextLog = 0.1;
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          written += chunk.length;
          if (expected > 0 && written / expected >= nextLog) {
            logd('model', 'download ${(written * 100 ~/ expected)}%');
            nextLog += 0.1;
          }
        }
      } finally {
        await sink.close();
      }
      if (written == 0 || (expected > 0 && written != expected)) {
        await part.delete();
        throw ModelDownloadException(
          'incomplete download: got $written of $expected bytes',
        );
      }
      await part.rename(destPath);
      logd('model', 'download complete: $written bytes -> $destPath');
      return destPath;
    } finally {
      client.close(force: true);
    }
  }
}
