import 'dart:convert';

/// A note as stored in a backup. Audio files and benchmark runs are not
/// included: a backup carries text only (transcript, summary, tasks).
/// The backup was written by a different app version than this one reads.
class BackupVersionException extends FormatException {
  const BackupVersionException(super.message);
}

class BackupNote {
  const BackupNote({
    required this.syncId,
    required this.title,
    required this.transcript,
    required this.summary,
    required this.tasks,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String syncId;
  final String title;
  final String transcript;
  final String summary;
  final String tasks;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Tombstone: a deleted note is kept so the deletion can also be restored.
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  /// Same visible content (ignores timestamps).
  bool sameContentAs(BackupNote o) =>
      title == o.title &&
      transcript == o.transcript &&
      summary == o.summary &&
      tasks == o.tasks &&
      isDeleted == o.isDeleted;

  Map<String, Object?> toJson() => {
    'syncId': syncId,
    'title': title,
    'transcript': transcript,
    'summary': summary,
    'tasks': tasks,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'deletedAt': deletedAt?.toUtc().toIso8601String(),
  };

  factory BackupNote.fromJson(Map<String, Object?> j) {
    String str(String k) {
      final v = j[k];
      if (v is! String) throw FormatException('Backup note: bad "$k"');
      return v;
    }

    DateTime date(String k) => DateTime.parse(str(k));
    final del = j['deletedAt'];
    final syncId = str('syncId');
    if (syncId.isEmpty) throw const FormatException('Backup note: empty id');
    return BackupNote(
      syncId: syncId,
      title: str('title'),
      transcript: str('transcript'),
      summary: str('summary'),
      tasks: str('tasks'),
      createdAt: date('createdAt'),
      updatedAt: date('updatedAt'),
      deletedAt: del == null ? null : DateTime.parse(del as String),
    );
  }
}

/// The decrypted payload of a backup file.
class BackupPayload {
  const BackupPayload({required this.exportedAt, required this.notes});

  static const int currentVersion = 1;

  final DateTime exportedAt;
  final List<BackupNote> notes;

  List<int> toBytes() => utf8.encode(
    jsonEncode({
      'version': currentVersion,
      'exportedAt': exportedAt.toUtc().toIso8601String(),
      'notes': [for (final n in notes) n.toJson()],
    }),
  );

  factory BackupPayload.fromBytes(List<int> bytes) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const FormatException('Backup contents are not valid');
    }
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Backup contents are not valid');
    }
    final version = decoded['version'];
    if (version != currentVersion) {
      throw BackupVersionException('Unsupported backup version: $version');
    }
    final notes = decoded['notes'];
    final exportedAt = decoded['exportedAt'];
    if (notes is! List || exportedAt is! String) {
      throw const FormatException('Backup contents are not valid');
    }
    return BackupPayload(
      exportedAt: DateTime.parse(exportedAt),
      notes: [
        for (final n in notes) BackupNote.fromJson(n as Map<String, Object?>),
      ],
    );
  }
}
