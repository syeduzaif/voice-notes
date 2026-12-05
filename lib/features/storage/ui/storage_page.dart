import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/log.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/error_card.dart';
import '../../../core/widgets/error_copy.dart';
import '../storage_format.dart';
import '../storage_providers.dart';
import '../storage_service.dart';

bool _largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) >= 21;

/// Settings > Storage: what the app stores, and delete for downloaded models
/// and unfinished downloads. Notes and the database are never deleted here.
class StoragePage extends ConsumerWidget {
  const StoragePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(storageReportProvider);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Storage')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSpace.maxReadingWidth),
          child: report.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, st) {
              logd('storage', 'could not read sizes: ${e.runtimeType}');
              return ListView(
                padding: const EdgeInsets.all(AppSpace.pageGutter),
                children: [
                  ErrorCard.copy(
                    ErrorCopies.storageReadFailed,
                    actions: [
                      TextButton(
                        key: const Key('storage-retry'),
                        onPressed: () => ref.invalidate(storageReportProvider),
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ],
              );
            },
            data: (r) => _Body(report: r, theme: theme),
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.report, required this.theme});

  final StorageReport report;
  final ThemeData theme;

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    ModelFile m,
  ) async {
    if (ref.read(modelsInUseProvider)) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${m.label}?'),
        content: Text(
          'This frees ${formatBytes(m.bytes)}. Your notes are not affected. '
          '${m.isSpeech ? 'The speech model downloads again the next time a '
                    'recording is transcribed.' : 'You can download it again later.'}',
        ),
        actions: [
          TextButton(
            key: const Key('storage-cancel'),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('storage-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    // A run may have started while the dialog was open.
    if (ref.read(modelsInUseProvider)) return;
    await _guard(context, () => deleteModelFile(ref, m.id));
  }

  Future<void> _removeParts(BuildContext context, WidgetRef ref) async {
    await _guard(context, () async {
      await ref.read(storageServiceProvider).removePartials();
      ref.invalidate(storageReportProvider);
    });
  }

  Future<void> _guard(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (e, st) {
      loge('storage', 'delete failed', e, st);
      if (context.mounted) {
        await showErrorDialog(context, ErrorCopies.storageDeleteFailed);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inUse = ref.watch(modelsInUseProvider);
    final cs = theme.colorScheme;
    final divider = Divider(height: 1, color: cs.outlineVariant);
    final notesDb = report.databaseBytes;
    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpace.lg),
      children: [
        _SummaryCard(report: report),
        const _Heading('Models'),
        for (final m in report.models)
          _RowItem(
            key: Key('storage-model-${m.id}'),
            title: m.label,
            subtitle: !m.present
                ? 'Not downloaded. It downloads when needed.'
                : inUse
                ? '${formatBytes(m.bytes)}. In use. Try again when it '
                      'finishes.'
                : '${formatBytes(m.bytes)}. Downloaded',
            action: m.present
                ? TextButton(
                    key: Key('storage-delete-${m.id}'),
                    onPressed: inUse
                        ? null
                        : () => _confirmDelete(context, ref, m),
                    child: const Text('Delete'),
                  )
                : null,
          ),
        if (report.partialBytes > 0)
          _RowItem(
            key: const Key('storage-parts'),
            title: 'Unfinished download',
            subtitle: formatBytes(report.partialBytes),
            action: TextButton(
              key: const Key('storage-remove-parts'),
              onPressed: () => _removeParts(context, ref),
              child: const Text('Remove'),
            ),
          ),
        divider,
        const _Heading('Recordings'),
        _RowItem(
          key: const Key('storage-recordings'),
          title: 'Recordings',
          subtitle:
              '${formatBytes(report.recordingsBytes)}. '
              '${_audioNotes(report.audioNoteCount)}',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.pageGutter),
          child: Text(
            'To remove one recording and keep its text, open the note and use '
            'the menu at the top.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
        divider,
        const _Heading('Notes'),
        _RowItem(
          key: const Key('storage-notes'),
          title: 'Notes and settings',
          subtitle:
              '${formatBytes(notesDb)}. ${report.noteCount} '
              '${report.noteCount == 1 ? 'note' : 'notes'}. Not deleted here.',
        ),
      ],
    );
  }

  static String _audioNotes(int n) => switch (n) {
    0 => 'No notes have audio',
    1 => '1 note has audio',
    _ => '$n notes have audio',
  };
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.report});

  final StorageReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final total = report.totalBytes;
    final parts = [
      (report.modelsBytes, cs.primary, 'Models'),
      (report.recordingsBytes, cs.tertiary, 'Recordings'),
      (report.databaseBytes, cs.outline, 'Notes'),
    ];
    int flex(int bytes) =>
        bytes <= 0 ? 0 : (bytes * 1000 ~/ total).clamp(1, 1000);
    return Card(
      margin: const EdgeInsets.all(AppSpace.pageGutter),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              formatBytes(total),
              key: const Key('storage-total'),
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpace.xxs),
            Text(
              'Used by Voice Notes on this phone',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            if (total > 0) ...[
              const SizedBox(height: AppSpace.sm),
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 12,
                    child: Row(
                      children: [
                        for (final (bytes, color, _) in parts)
                          if (flex(bytes) > 0)
                            Expanded(
                              flex: flex(bytes),
                              child: ColoredBox(color: color),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpace.sm),
            // The legend carries the numbers, so colour is never the only cue.
            Wrap(
              spacing: AppSpace.md,
              runSpacing: AppSpace.xxs,
              children: [
                for (final (bytes, color, name) in parts)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ExcludeSemantics(
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpace.xxs),
                      Text(
                        '$name ${formatBytes(bytes)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.md,
          AppSpace.md,
          AppSpace.md,
          AppSpace.xs,
        ),
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

/// A row with a title, a subtitle and an optional action. At large text the
/// action drops under the text at full width.
class _RowItem extends StatelessWidget {
  const _RowItem({
    required this.title,
    required this.subtitle,
    this.action,
    super.key,
  });

  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    if (action != null && _largeText(context)) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.pageGutter,
          vertical: AppSpace.xs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.bodyLarge),
            Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
            action!,
          ],
        ),
      );
    }
    return ListTile(
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: action,
    );
  }
}
