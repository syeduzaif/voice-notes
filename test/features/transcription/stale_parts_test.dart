// QA-005 (Cancel then Download at once) and QA-006 (stale .part cleanup).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/transcription/model_downloader.dart';

void main() {
  late Directory tmp;
  setUp(() async => tmp = await Directory.systemTemp.createTemp('parts'));
  tearDown(() => tmp.delete(recursive: true));

  group('removeStaleParts', () {
    test('removes .part files and never touches finished models', () async {
      final model = File('${tmp.path}/model.gguf')..writeAsBytesSync([1, 2, 3]);
      final other = File('${tmp.path}/notes.txt')..writeAsBytesSync([4]);
      final part = File('${tmp.path}/model.gguf.part')..writeAsBytesSync([9]);
      final removed = await ModelDownloader.removeStaleParts([tmp.path]);
      expect(removed, 1);
      expect(part.existsSync(), isFalse);
      expect(model.readAsBytesSync(), [1, 2, 3]);
      expect(other.existsSync(), isTrue);
    });

    test('a missing folder is fine', () async {
      expect(await ModelDownloader.removeStaleParts(['${tmp.path}/nope']), 0);
    });

    test('keeps a .part newer than the cutoff (current attempt)', () async {
      final part = File('${tmp.path}/a.bin.part')..writeAsBytesSync([9]);
      final cutoff = DateTime.now().subtract(const Duration(hours: 1));
      expect(
        await ModelDownloader.removeStaleParts([tmp.path], olderThan: cutoff),
        0,
      );
      expect(part.existsSync(), isTrue);
      part.setLastModifiedSync(cutoff.subtract(const Duration(minutes: 1)));
      expect(
        await ModelDownloader.removeStaleParts([tmp.path], olderThan: cutoff),
        1,
      );
    });

    test('does not delete the .part of a download in progress', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((req) async {
        req.response
          ..contentLength = 100000
          ..add(List.filled(1000, 1));
        await req.response.flush();
      });
      final dest = '${tmp.path}/m.bin';
      final token = DownloadCancelToken();
      final run = ModelDownloader().ensure(
        Uri.parse('http://127.0.0.1:${server.port}/m'),
        dest,
        cancel: token,
      );
      final expectation = expectLater(
        run,
        throwsA(isA<ModelDownloadCancelled>()),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(File('$dest.part').existsSync(), isTrue);
      expect(await ModelDownloader.removeStaleParts([tmp.path]), 0);
      expect(File('$dest.part').existsSync(), isTrue);
      token.cancel();
      await expectation;
    });
  });

  test(
    'Cancel then Download at once: the new run gets its own clean .part',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      var requests = 0;
      final body = List<int>.filled(2000, 5);
      server.listen((req) async {
        if (++requests == 1) {
          req.response
            ..contentLength = 100000
            ..add(List.filled(1000, 1));
          await req.response.flush(); // stalls
          return;
        }
        req.response
          ..contentLength = body.length
          ..add(body);
        await req.response.close();
      });
      final uri = Uri.parse('http://127.0.0.1:${server.port}/m');
      final dest = '${tmp.path}/m.bin';
      final token = DownloadCancelToken();
      final first = ModelDownloader().ensure(uri, dest, cancel: token);
      final firstDone = expectLater(
        first,
        throwsA(isA<ModelDownloadCancelled>()),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      token.cancel();
      // No await in between: the second attempt starts while the first is still
      // cleaning up its .part file.
      final second = ModelDownloader().ensure(uri, dest, expectedBytes: 2000);
      await firstDone;
      expect(await second, dest);
      expect(File(dest).readAsBytesSync(), body);
      expect(File('$dest.part').existsSync(), isFalse);
    },
  );
}
