import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/transcription/model_downloader.dart';

void main() {
  late HttpServer server;
  late Directory tmp;
  late String dest;

  Future<void> serve(Future<void> Function(HttpRequest req) handler) async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(handler);
  }

  Uri url() => Uri.parse('http://127.0.0.1:${server.port}/m.bin');

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('dl');
    dest = '${tmp.path}/models/ggml-tiny.bin';
  });

  tearDown(() async {
    await server.close(force: true);
    await tmp.delete(recursive: true);
  });

  test('downloads, renames and leaves no .part file', () async {
    final body = List<int>.generate(5000, (i) => i % 256);
    await serve((req) async {
      req.response
        ..contentLength = body.length
        ..add(body);
      await req.response.close();
    });

    final path = await ModelDownloader().ensure(url(), dest);

    expect(await File(path).readAsBytes(), body);
    expect(await File('$dest.part').exists(), isFalse);
  });

  test('skips the network when the model already exists', () async {
    await serve((req) async {
      req.response.statusCode = 500;
      await req.response.close();
    });
    await File(dest).create(recursive: true);
    await File(dest).writeAsBytes([1, 2, 3]);

    expect(await ModelDownloader().ensure(url(), dest), dest);
    expect(await File(dest).readAsBytes(), [1, 2, 3]);
  });

  test('HTTP error throws and leaves no final file', () async {
    await serve((req) async {
      req.response.statusCode = 404;
      await req.response.close();
    });

    await expectLater(
      ModelDownloader().ensure(url(), dest),
      throwsA(isA<ModelDownloadException>()),
    );
    expect(await File(dest).exists(), isFalse);
  });

  test('truncated download is rejected, not kept as the model', () async {
    await serve((req) async {
      // Promise 1000 bytes, send 10, then drop the connection.
      final socket = await req.response.detachSocket(writeHeaders: false);
      socket.write('HTTP/1.1 200 OK\r\nContent-Length: 1000\r\n\r\n');
      socket.add(List.filled(10, 7));
      await socket.flush();
      socket.destroy();
    });

    await expectLater(ModelDownloader().ensure(url(), dest), throwsA(anything));
    expect(await File(dest).exists(), isFalse);
  });

  group('progress, cancel and failure paths', () {
    test('reports progress from 0 up to the full size', () async {
      final body = List<int>.generate(20000, (i) => i % 256);
      await serve((req) async {
        req.response.contentLength = body.length;
        for (var i = 0; i < body.length; i += 5000) {
          req.response.add(body.sublist(i, i + 5000));
          await req.response.flush();
        }
        await req.response.close();
      });
      final seen = <(int, int)>[];

      await ModelDownloader().ensure(
        url(),
        dest,
        onProgress: (received, total) => seen.add((received, total)),
      );

      expect(seen.first, (0, 20000));
      expect(seen.last, (20000, 20000));
      final received = seen.map((e) => e.$1).toList();
      expect(received, orderedEquals([...received]..sort()));
      expect(seen.every((e) => e.$2 == 20000), isTrue);
    });

    test('expectedBytes: a file of the wrong size is replaced', () async {
      final body = List<int>.filled(300, 9);
      await serve((req) async {
        req.response
          ..contentLength = body.length
          ..add(body);
        await req.response.close();
      });
      await File(dest).create(recursive: true);
      await File(dest).writeAsBytes([1, 2, 3]); // corrupt older file

      await ModelDownloader().ensure(url(), dest, expectedBytes: 300);

      expect(await File(dest).length(), 300);
      expect(await File('$dest.part').exists(), isFalse);
    });

    test('expectedBytes: a file of the right size is not downloaded', () async {
      await serve((req) async {
        req.response.statusCode = 500;
        await req.response.close();
      });
      await File(dest).create(recursive: true);
      await File(dest).writeAsBytes(List.filled(50, 1));

      expect(
        await ModelDownloader().ensure(url(), dest, expectedBytes: 50),
        dest,
      );
    });

    test('expectedBytes: a size that differs from the server fails', () async {
      await serve((req) async {
        req.response
          ..contentLength = 10
          ..add(List.filled(10, 1));
        await req.response.close();
      });

      await expectLater(
        ModelDownloader().ensure(url(), dest, expectedBytes: 99),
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
    });

    test(
      'cancel mid-stream aborts, removes .part and leaves no model',
      () async {
        final started = Completer<void>();
        await serve((req) async {
          req.response.contentLength = 1000000;
          req.response.add(List.filled(1000, 1));
          await req.response.flush();
          started.complete();
          // Then stall: the server never finishes.
          await Future<void>.delayed(const Duration(seconds: 30));
        });
        final token = DownloadCancelToken();

        final run = ModelDownloader().ensure(url(), dest, cancel: token);
        final outcome = expectLater(
          run,
          throwsA(isA<ModelDownloadCancelled>()),
        );
        await started.future;
        await Future<void>.delayed(const Duration(milliseconds: 200));
        token.cancel();
        await outcome;

        expect(await File(dest).exists(), isFalse);
        expect(await File('$dest.part').exists(), isFalse);
      },
    );

    test('cancelled before the request: nothing is requested', () async {
      var hits = 0;
      await serve((req) async {
        hits++;
        await req.response.close();
      });
      final token = DownloadCancelToken()..cancel();

      await expectLater(
        ModelDownloader().ensure(url(), dest, cancel: token),
        throwsA(isA<ModelDownloadCancelled>()),
      );
      expect(hits, 0);
    });

    test(
      'a stale .part from a killed run is discarded, never loaded',
      () async {
        final body = List<int>.filled(100, 5);
        await serve((req) async {
          req.response
            ..contentLength = body.length
            ..add(body);
          await req.response.close();
        });
        await Directory(File(dest).parent.path).create(recursive: true);
        await File('$dest.part').writeAsBytes(List.filled(40, 0));

        await ModelDownloader().ensure(url(), dest);

        expect(await File(dest).readAsBytes(), body);
      },
    );

    test('server error is classified and leaves nothing behind', () async {
      await serve((req) async {
        req.response.statusCode = 503;
        await req.response.close();
      });
      await expectLater(
        ModelDownloader().ensure(url(), dest),
        throwsA(
          isA<ModelDownloadException>().having(
            (e) => e.kind,
            'kind',
            ModelDownloadFailure.server,
          ),
        ),
      );
      expect(await File('$dest.part').exists(), isFalse);
    });

    test('no internet is classified as a network failure', () async {
      // A closed port: connection refused.
      final probe = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final port = probe.port;
      await probe.close(force: true);
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);

      await expectLater(
        ModelDownloader().ensure(
          Uri.parse('http://127.0.0.1:$port/m.bin'),
          dest,
        ),
        throwsA(
          isA<ModelDownloadException>().having(
            (e) => e.kind,
            'kind',
            ModelDownloadFailure.network,
          ),
        ),
      );
      expect(await File(dest).exists(), isFalse);
    });

    test('a stalled server counts as a network failure', () async {
      await serve((req) async {
        req.response.contentLength = 1000000;
        req.response.add(List.filled(1000, 1));
        await req.response.flush();
        await Future<void>.delayed(const Duration(seconds: 30));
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

    test('a connection dropped mid-file leaves no .part file', () async {
      await serve((req) async {
        final socket = await req.response.detachSocket(writeHeaders: false);
        socket.write('HTTP/1.1 200 OK\r\nContent-Length: 1000\r\n\r\n');
        socket.add(List.filled(10, 7));
        await socket.flush();
        socket.destroy();
      });
      await expectLater(
        ModelDownloader().ensure(url(), dest),
        throwsA(anything),
      );
      expect(await File('$dest.part').exists(), isFalse);
      expect(await File(dest).exists(), isFalse);
    });

    test(
      'an unwritable destination is classified as a storage failure',
      () async {
        final body = List<int>.filled(100, 5);
        await serve((req) async {
          req.response
            ..contentLength = body.length
            ..add(body);
          await req.response.close();
        });
        // A file where the models directory should be: create(recursive) fails.
        final blocker = File('${tmp.path}/blocked');
        await blocker.writeAsString('x');

        await expectLater(
          ModelDownloader().ensure(url(), '${blocker.path}/ggml.bin'),
          throwsA(
            isA<ModelDownloadException>().having(
              (e) => e.kind,
              'kind',
              ModelDownloadFailure.storage,
            ),
          ),
        );
      },
    );
  });
}
