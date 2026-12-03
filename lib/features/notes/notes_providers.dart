import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/app_database.dart';
import 'data/notes_repository.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase(openAppDatabase());
  ref.onDispose(db.close);
  return db;
});

final notesRepositoryProvider = Provider<NotesRepository>(
  (ref) => NotesRepository(ref.watch(databaseProvider)),
);

final notesProvider = StreamProvider<List<Note>>(
  (ref) => ref.watch(notesRepositoryProvider).watchAll(),
);

final runsProvider = StreamProvider<List<TranscriptionRun>>(
  (ref) => ref.watch(notesRepositoryProvider).watchRuns(),
);

final noteProvider = StreamProvider.family<Note?, int>(
  (ref, id) => ref.watch(notesRepositoryProvider).watchOne(id),
);

final summaryRunsProvider = StreamProvider<List<SummaryRun>>(
  (ref) => ref.watch(notesRepositoryProvider).watchSummaryRuns(),
);
