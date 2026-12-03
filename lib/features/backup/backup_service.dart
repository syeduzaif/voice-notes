import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/app_database.dart';
import '../notes/notes_providers.dart';
import 'backup_crypto.dart';
import 'backup_models.dart';
import 'merge.dart';

/// Exports every note as an encrypted file and merges such a file back in.
class BackupService {
  BackupService(this._db, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  /// All notes, including soft-deleted ones (tombstones).
  Future<List<BackupNote>> snapshot() async {
    final rows = await _db.select(_db.notes).get();
    return [
      for (final n in rows)
        if (n.syncId != null)
          BackupNote(
            syncId: n.syncId!,
            title: n.title,
            transcript: n.transcript,
            summary: n.summary,
            tasks: n.tasks,
            createdAt: n.createdAt,
            updatedAt: n.updatedAt,
            deletedAt: n.deletedAt,
          ),
    ];
  }

  Future<Uint8List> export(
    String passphrase, {
    KdfParams params = KdfParams.standard,
  }) async {
    final payload = BackupPayload(exportedAt: _now(), notes: await snapshot());
    return encryptBackup(payload.toBytes(), passphrase, params: params);
  }

  /// Decrypts [file] and merges it into the database. Nothing is written if
  /// decryption or parsing fails.
  Future<MergeSummary> import(Uint8List file, String passphrase) async {
    final plain = await decryptBackup(file, passphrase);
    final payload = BackupPayload.fromBytes(plain);
    final plan = planMerge(local: await snapshot(), incoming: payload.notes);

    await _db.transaction(() async {
      for (final n in plan.inserts) {
        await _db
            .into(_db.notes)
            .insert(
              NotesCompanion.insert(
                title: Value(n.title),
                transcript: Value(n.transcript),
                summary: Value(n.summary),
                tasks: Value(n.tasks),
                syncId: Value(n.syncId),
                createdAt: n.createdAt,
                updatedAt: n.updatedAt,
                deletedAt: Value(n.deletedAt),
              ),
            );
      }
      for (final n in plan.updates) {
        // audioPath is deliberately left alone: a backup has no audio, and the
        // recording on this phone must not be detached from its note.
        await (_db.update(
          _db.notes,
        )..where((t) => t.syncId.equals(n.syncId))).write(
          NotesCompanion(
            title: Value(n.title),
            transcript: Value(n.transcript),
            summary: Value(n.summary),
            tasks: Value(n.tasks),
            updatedAt: Value(n.updatedAt),
            deletedAt: Value(n.deletedAt),
          ),
        );
      }
    });
    return plan.summary;
  }
}

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(ref.watch(databaseProvider)),
);
