import 'backup_models.dart';

/// What importing a backup will do, per note.
class MergePlan {
  MergePlan({
    required this.inserts,
    required this.updates,
    required this.unchanged,
    required this.keptLocal,
  });

  /// Notes this phone has never seen.
  final List<BackupNote> inserts;

  /// Notes the backup has a newer version of.
  final List<BackupNote> updates;

  /// Identical content on both sides.
  final int unchanged;

  /// Content differs but this phone's copy is newer (or equal), so it wins.
  final int keptLocal;

  MergeSummary get summary => MergeSummary(
    added: inserts.length,
    updated: updates.length,
    unchanged: unchanged,
    keptLocal: keptLocal,
  );
}

class MergeSummary {
  const MergeSummary({
    required this.added,
    required this.updated,
    required this.unchanged,
    required this.keptLocal,
  });

  final int added;
  final int updated;
  final int unchanged;
  final int keptLocal;

  int get conflicts => updated + keptLocal;
}

/// Last-writer-wins merge, per note, keyed by `syncId`.
///
/// - Unknown id: insert.
/// - Same content: nothing to do.
/// - Different content: the copy with the later `updatedAt` wins; on a tie the
///   local copy wins, so importing the same backup twice is a no-op.
///
/// Deletions are tombstones with their own `updatedAt`, so a newer edit beats
/// an older delete and vice versa. This is deliberately simple: there is no
/// per-field merge, so two edits to one note on different phones keep only the
/// newer one.
MergePlan planMerge({
  required List<BackupNote> local,
  required List<BackupNote> incoming,
}) {
  final byId = {for (final n in local) n.syncId: n};
  final inserts = <BackupNote>[];
  final updates = <BackupNote>[];
  var unchanged = 0;
  var keptLocal = 0;
  final seen = <String>{};

  for (final inc in incoming) {
    // A backup repeating an id is malformed; keep the first, ignore the rest.
    if (!seen.add(inc.syncId)) continue;
    final cur = byId[inc.syncId];
    if (cur == null) {
      inserts.add(inc);
    } else if (cur.sameContentAs(inc)) {
      unchanged++;
    } else if (inc.updatedAt.isAfter(cur.updatedAt)) {
      updates.add(inc);
    } else {
      keptLocal++;
    }
  }
  return MergePlan(
    inserts: inserts,
    updates: updates,
    unchanged: unchanged,
    keptLocal: keptLocal,
  );
}
