import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notes_providers.dart';

class NotesPage extends ConsumerWidget {
  const NotesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(notesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Voice Notes')),
      body: notes.when(
        data: (items) => items.isEmpty
            ? const Center(child: Text('No notes yet'))
            : ListView.builder(
                itemCount: items.length,
                itemBuilder: (_, i) => ListTile(
                  title: Text(
                    items[i].title.isEmpty ? 'Untitled note' : items[i].title,
                  ),
                  subtitle: Text(items[i].createdAt.toIso8601String()),
                ),
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load notes: $e')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => ref.read(notesRepositoryProvider).create(),
        tooltip: 'New note',
        child: const Icon(Icons.add),
      ),
    );
  }
}
