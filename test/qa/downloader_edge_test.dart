// QA pass 1: download edge cases (stale .part, wrong size, cancel).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/transcription/model_downloader.dart';

void main() {
  late HttpServer server;
  late Directory tmp;
  late String dest;

  Future<void> serve(Future<void> Function(HttpRequest) h) async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(h);
  }

  Uri url() => Uri.parse('http://127.0.0.1:${server.port}/m.bin');

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('qadl');
    dest = '${tmp.path}/models/m.bin';
  });
  tearDown(() async {
    await server.close(force: true);
    await tmp.delete(recursive: true);
  });

  test('a stale .part is replaced, never reused', () async {
    final body = List<int>.filled(1000, 7);
    await serve((req) async {
      req.response
        ..contentLength = body.length
        ..add(body);
      await req.response.close();
    });
    await File('$dest.part').create(recursive: true);
    await File('$dest.part').writeAsBytes(List.filled(500, 1));
    await ModelDownloader().ensure(url(), dest, expectedBytes: 1000);
    expect(await File(dest).readAsBytes(), body);
    expect(await File('$dest.part').exists(), isFalse);
  });

  test('an existing file of the wrong size is downloaded again', () async {
    final body = List<int>.filled(1000, 9);
    await serve((req) async {
      req.response
        ..contentLength = body.length
        ..add(body);
      await req.response.close();
    });
    await File(dest).create(recursive: true);
    await File(dest).writeAsBytes(List.filled(10, 1));
    await ModelDownloader().ensure(url(), dest, expectedBytes: 1000);
    expect((await File(dest).length()), 1000);
  });

  test(
    'server sends a different size than expected: error, nothing kept',
    () async {
      await serve((req) async {
        req.response
          ..contentLength = 400
          ..add(List.filled(400, 1));
        await req.response.close();
      });
      await expectLater(
        ModelDownloader().ensure(url(), dest, expectedBytes: 1000),
        throwsA(
          isA<ModelDownloadException>().having(
            (e) => e.kind,
            'kind',
            ModelDownloadFailure.incomplete,
          ),
        ),
      );
      expect(await File(dest).exists(), isFalse);
      expect(await File('$dest.part').exists(), isFalse);
    },
  );

  test('cancel while the server stalls aborts at once and cleans up', () async {
    await serve((req) async {
      req.response
        ..contentLength = 100000
        ..add(List.filled(1000, 1));
      await req.response.flush();
      // never finishes
    });
    final token = DownloadCancelToken();
    final f = ModelDownloader().ensure(url(), dest, cancel: token);
    final expectation = expectLater(f, throwsA(isA<ModelDownloadCancelled>()));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    token.cancel();
    await expectation.timeout(const Duration(seconds: 5));
    expect(await File(dest).exists(), isFalse);
    expect(await File('$dest.part').exists(), isFalse);
  });

  test('a cancelled token before the start touches no file', () async {
    await serve((req) async => req.response.close());
    final token = DownloadCancelToken()..cancel();
    await expectLater(
      ModelDownloader().ensure(url(), dest, cancel: token),
      throwsA(isA<ModelDownloadCancelled>()),
    );
    expect(await File('$dest.part').exists(), isFalse);
  });

  test('a stalled connection times out as a network failure', () async {
    await serve((req) async {
      req.response.contentLength = 100;
      await req.response.flush();
    });
    await expectLater(
      ModelDownloader(stallTimeout: const Duration(milliseconds: 300))
          .ensure(url(), dest),
      throwsA(
        isA<ModelDownloadException>().having(
          (e) => e.kind,
          'kind',
          ModelDownloadFailure.network,
        ),
      ),
    );
    expect(await File('$dest.part').exists(), isFalse);
  });
}
