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
}
