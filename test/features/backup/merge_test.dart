import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/backup/backup_models.dart';
import 'package:voice_notes_local/features/backup/merge.dart';

DateTime t(int m) => DateTime.utc(2026, 1, 1, 0, m);

BackupNote note(
  String id, {
  String text = 'x',
  int updated = 0,
  int? deleted,
}) => BackupNote(
  syncId: id,
  title: '',
  transcript: text,
  summary: '',
  tasks: '',
  createdAt: t(0),
  updatedAt: t(updated),
  deletedAt: deleted == null ? null : t(deleted),
);

void main() {
  test('unknown notes are inserted', () {
    final plan = planMerge(local: [note('a')], incoming: [note('b')]);
    expect(plan.inserts.map((n) => n.syncId), ['b']);
    expect(plan.summary.added, 1);
  });

  test('identical notes are unchanged', () {
    final plan = planMerge(local: [note('a')], incoming: [note('a')]);
    expect(plan.summary.unchanged, 1);
    expect(plan.inserts, isEmpty);
    expect(plan.updates, isEmpty);
  });

  test('newer incoming version wins', () {
    final plan = planMerge(
      local: [note('a', text: 'old', updated: 1)],
      incoming: [note('a', text: 'new', updated: 5)],
    );
    expect(plan.updates.single.transcript, 'new');
    expect(plan.summary.keptLocal, 0);
  });

  test('older incoming version loses to this phone', () {
    final plan = planMerge(
      local: [note('a', text: 'mine', updated: 9)],
      incoming: [note('a', text: 'theirs', updated: 2)],
    );
    expect(plan.updates, isEmpty);
    expect(plan.summary.keptLocal, 1);
  });

  test('a tie keeps the local copy', () {
    final plan = planMerge(
      local: [note('a', text: 'mine', updated: 3)],
      incoming: [note('a', text: 'theirs', updated: 3)],
    );
    expect(plan.updates, isEmpty);
    expect(plan.summary.keptLocal, 1);
  });

  test('a newer delete beats an older edit', () {
    final plan = planMerge(
      local: [note('a', text: 'edited', updated: 2)],
      incoming: [note('a', text: 'edited', updated: 6, deleted: 6)],
    );
    expect(plan.updates.single.isDeleted, isTrue);
  });

  test('a newer edit beats an older delete', () {
    final plan = planMerge(
      local: [note('a', updated: 6, deleted: 6)],
      incoming: [note('a', text: 'revived', updated: 8)],
    );
    expect(plan.updates.single.isDeleted, isFalse);
    expect(plan.updates.single.transcript, 'revived');
  });

  test('importing the same backup twice changes nothing the second time', () {
    final backup = [note('a', text: 'one', updated: 4), note('b', updated: 1)];
    final first = planMerge(local: [], incoming: backup);
    final second = planMerge(local: first.inserts, incoming: backup);
    expect(second.inserts, isEmpty);
    expect(second.updates, isEmpty);
    expect(second.summary.unchanged, 2);
  });

  test('a repeated id inside a backup is only used once', () {
    final plan = planMerge(
      local: [],
      incoming: [
        note('a', text: 'first'),
        note('a', text: 'second'),
      ],
    );
    expect(plan.inserts.single.transcript, 'first');
  });
}
