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

class SearchOpen extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final searchOpenProvider = NotifierProvider<SearchOpen, bool>(SearchOpen.new);

class SearchQuery extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

final searchQueryProvider = NotifierProvider<SearchQuery, String>(
  SearchQuery.new,
);

/// Notes shown on the home screen: everything, or the search results.
final notesProvider = StreamProvider<List<Note>>(
  (ref) =>
      ref.watch(notesRepositoryProvider).search(ref.watch(searchQueryProvider)),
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
