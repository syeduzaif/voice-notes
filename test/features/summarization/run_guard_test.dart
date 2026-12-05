// QA-007: a summarizer replaced mid-run is only disposed after the run ends.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/summarization/summarizer.dart';

void main() {
  test('whenIdle completes at once when nothing runs', () async {
    final g = RunGuard();
    expect(g.busy, isFalse);
    await g.whenIdle().timeout(const Duration(seconds: 1));
  });

  test('whenIdle waits for the running work, then completes', () async {
    final g = RunGuard();
    final gate = Completer<int>();
    final run = g.run(() => gate.future);
    var disposed = false;
    final dispose = g.whenIdle().then((_) => disposed = true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(g.busy, isTrue);
    expect(disposed, isFalse, reason: 'must not dispose mid-run');
    gate.complete(7);
    expect(await run, 7);
    await dispose;
    expect(disposed, isTrue);
    expect(g.busy, isFalse);
  });

  test('a failing run still releases the guard', () async {
    final g = RunGuard();
    await expectLater(
      g.run<void>(() async => throw StateError('x')),
      throwsStateError,
    );
    expect(g.busy, isFalse);
    await g.whenIdle().timeout(const Duration(seconds: 1));
  });

  test('waits for every overlapping run', () async {
    final g = RunGuard();
    final a = Completer<void>();
    final b = Completer<void>();
    unawaited(g.run(() => a.future));
    unawaited(g.run(() => b.future));
    var idle = false;
    unawaited(g.whenIdle().then((_) => idle = true));
    a.complete();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(idle, isFalse);
    b.complete();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(idle, isTrue);
  });
}
