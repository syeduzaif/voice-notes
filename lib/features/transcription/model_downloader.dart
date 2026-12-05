import 'dart:async';
import 'dart:io';

import '../../core/log.dart';

/// Why a download failed, so the UI can say something useful without showing
/// raw exception text.
enum ModelDownloadFailure { network, server, storage, incomplete, other }

class ModelDownloadException implements Exception {
  ModelDownloadException(
    this.message, {
    this.kind = ModelDownloadFailure.other,
  });
  final String message;
  final ModelDownloadFailure kind;
  @override
  String toString() => 'ModelDownloadException: $message';
}

/// Thrown by [ModelDownloader.ensure] when the caller cancelled. Not a failure.
class ModelDownloadCancelled implements Exception {
  @override
  String toString() => 'ModelDownloadCancelled';
}

/// Lets the caller stop a running download. Cancelling aborts the connection
/// at once (even when the server has stalled) and the `.part` file is removed.
class DownloadCancelToken {
  bool _cancelled = false;
  void Function()? _onCancel;

  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _onCancel?.call();
  }
}

/// Called with the bytes received so far and the total (-1 when unknown).
typedef DownloadProgress = void Function(int received, int total);

/// Downloads a model file safely: streams to `<dest>.part`, checks the byte
/// count against Content-Length (and [ensure]'s `expectedBytes` when known),
/// then renames. A killed, cancelled or truncated download therefore never
/// leaves a half-written file at the destination (which the native loader
/// would reject with "failed to load model"). A leftover `.part` is never
/// resumed or loaded: the next attempt starts the file again.
class ModelDownloader {
  ModelDownloader({
    HttpClient Function()? clientFactory,
    this.stallTimeout = const Duration(seconds: 60),
  }) : _clientFactory = clientFactory ?? HttpClient.new;

  /// A connection that delivers nothing for this long counts as lost, so the
  /// user sees Retry instead of a frozen bar.
  final Duration stallTimeout;

  final HttpClient Function() _clientFactory;

  /// Downloads in flight, by destination. A new attempt for the same file
  /// waits for the previous one to finish its cleanup, so two runs never share
  /// one `.part` file (QA-005: Cancel, then Download at once).
  static final Map<String, Future<void>> _inFlight = {};

  /// Deletes leftover `.part` files in [dirs] (a killed download can leave up
  /// to about 1.1 GB, QA-006). Only names ending in `.part` are touched, never
  /// a finished model, and never a file a running download is writing. With
  /// [olderThan], newer files are kept. Returns how many files were removed.
  static Future<int> removeStaleParts(
    Iterable<String> dirs, {
    DateTime? olderThan,
  }) async {
    var removed = 0;
    for (final dir in dirs) {
      try {
        final d = Directory(dir);
        if (!await d.exists()) continue;
        await for (final e in d.list(followLinks: false)) {
          if (e is! File || !e.path.endsWith('.part')) continue;
          final dest = e.path.substring(0, e.path.length - '.part'.length);
          if (_inFlight.containsKey(dest)) continue;
          if (olderThan != null &&
              !(await e.lastModified()).isBefore(olderThan)) {
            continue;
          }
          await e.delete();
          removed++;
        }
      } catch (e) {
        logd('model', 'stale .part cleanup skipped: ${e.runtimeType}');
      }
    }
    return removed;
  }

  /// Returns [destPath] once a complete file is in place. No-op if it exists
  /// (with exactly [expectedBytes] bytes when given, else any non-empty file).
  Future<String> ensure(
    Uri uri,
    String destPath, {
    int? expectedBytes,
    DownloadProgress? onProgress,
    DownloadCancelToken? cancel,
  }) async {
    final previous = _inFlight[destPath];
    final done = Completer<void>();
    _inFlight[destPath] = done.future;
    try {
      if (previous != null) await previous;
      return await _ensure(
        uri,
        destPath,
        expectedBytes: expectedBytes,
        onProgress: onProgress,
        cancel: cancel,
      );
    } finally {
      done.complete();
      if (identical(_inFlight[destPath], done.future)) {
        unawaited(_inFlight.remove(destPath));
      }
    }
  }

  Future<String> _ensure(
    Uri uri,
    String destPath, {
    int? expectedBytes,
    DownloadProgress? onProgress,
    DownloadCancelToken? cancel,
  }) async {
    final dest = File(destPath);
    if (await dest.exists()) {
      final length = await dest.length();
      if (expectedBytes == null ? length > 0 : length == expectedBytes) {
        return destPath;
      }
    }
    if (cancel?.isCancelled ?? false) throw ModelDownloadCancelled();

    final part = File('$destPath.part');
    final client = _clientFactory()..connectionTimeout = stallTimeout;
    cancel?._onCancel = () => client.close(force: true);
    try {
      await dest.parent.create(recursive: true);
      if (await part.exists()) await part.delete();
      logd('model', 'downloading $uri');
      final request = await client.getUrl(uri);
      final response = await request.close().timeout(stallTimeout);
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw ModelDownloadException(
          'HTTP ${response.statusCode} for $uri',
          kind: ModelDownloadFailure.server,
        );
      }
      final expected = response.contentLength; // -1 when unknown
      final total = expected > 0 ? expected : (expectedBytes ?? -1);
      final sink = part.openWrite();
      var written = 0;
      var nextLog = 0.1;
      onProgress?.call(0, total);
      try {
        await for (final chunk in response.timeout(stallTimeout)) {
          sink.add(chunk);
          written += chunk.length;
          onProgress?.call(written, total);
          if (expected > 0 && written / expected >= nextLog) {
            logd('model', 'download ${(written * 100 ~/ expected)}%');
            nextLog += 0.1;
          }
        }
      } finally {
        await sink.close();
      }
      if (cancel?.isCancelled ?? false) throw ModelDownloadCancelled();
      if (written == 0 ||
          (expected > 0 && written != expected) ||
          (expectedBytes != null && written != expectedBytes)) {
        throw ModelDownloadException(
          'incomplete download: got $written of ${expectedBytes ?? expected} '
          'bytes',
          kind: ModelDownloadFailure.incomplete,
        );
      }
      await part.rename(destPath);
      logd('model', 'download complete: $written bytes -> $destPath');
      return destPath;
    } catch (e) {
      await _discard(part);
      if (cancel?.isCancelled ?? false) throw ModelDownloadCancelled();
      throw _classify(e);
    } finally {
      cancel?._onCancel = null;
      client.close(force: true);
    }
  }

  static Future<void> _discard(File part) async {
    try {
      if (await part.exists()) await part.delete();
    } catch (_) {}
  }

  static Object _classify(Object e) {
    if (e is ModelDownloadException) return e;
    if (e is FileSystemException) {
      return ModelDownloadException(
        'could not write the model file',
        kind: ModelDownloadFailure.storage,
      );
    }
    if (e is SocketException ||
        e is HttpException ||
        e is TimeoutException ||
        e is HandshakeException ||
        e is TlsException) {
      return ModelDownloadException(
        'network error',
        kind: ModelDownloadFailure.network,
      );
    }
    return e;
  }
}
