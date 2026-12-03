import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notes/notes_providers.dart';

/// Real-time factor: engine time divided by audio length. Below 1.0 the phone
/// transcribes faster than real time.
double realTimeFactor({required int audioMs, required int elapsedMs}) =>
    audioMs <= 0 ? double.nan : elapsedMs / audioMs;

class BenchmarksPage extends ConsumerWidget {
  const BenchmarksPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runs = ref.watch(runsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Transcription benchmarks')),
      body: runs.when(
        data: (items) => items.isEmpty
            ? const Center(child: Text('No runs yet. Record a note first.'))
            : ListView.builder(
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final r = items[i];
                  final rtf = realTimeFactor(
                    audioMs: r.audioMs,
                    elapsedMs: r.elapsedMs,
                  );
                  return ListTile(
                    title: Text('${r.model}: RTF ${rtf.toStringAsFixed(2)}'),
                    subtitle: Text(
                      'audio ${(r.audioMs / 1000).toStringAsFixed(1)}s, '
                      'took ${(r.elapsedMs / 1000).toStringAsFixed(1)}s',
                    ),
                  );
                },
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
      ),
    );
  }
}
