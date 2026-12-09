import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../summarization/summarizer.dart';
import 'first_run_controller.dart';

/// Number of steps shown by [StepIndicator].
const kFirstRunStepCount = 4;

/// Presentational pieces of the first-run flow. The screens that wire them to
/// the controller live in `first_run_page.dart`.

class StepIndicator extends StatelessWidget {
  const StepIndicator({required this.index, super.key});

  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final label = 'Step $index of $kFirstRunStepCount';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.pageGutter,
        AppSpace.md,
        AppSpace.pageGutter,
        0,
      ),
      child: Semantics(
        label: label,
        excludeSemantics: true,
        child: Row(
          children: [
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            for (var i = 1; i <= kFirstRunStepCount; i++)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: AppSpace.xxs),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= index ? cs.primary : cs.outlineVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class StepLayout extends StatelessWidget {
  const StepLayout({required this.content, required this.footer, super.key});

  final List<Widget> content;
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.pageGutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: content,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.pageGutter,
            AppSpace.xs,
            AppSpace.pageGutter,
            AppSpace.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: footer,
          ),
        ),
      ],
    );
  }
}

class Promise extends StatelessWidget {
  const Promise({required this.icon, required this.text, super.key});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(icon, size: 24, color: theme.colorScheme.primary),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
        ],
      ),
    );
  }
}

class ModelCard extends StatelessWidget {
  const ModelCard({
    required this.model,
    required this.selected,
    required this.title,
    required this.detail,
    this.recommended = false,
    super.key,
  });

  final SummaryModel model;
  final bool selected;
  final String title;
  final String detail;
  final bool recommended;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: selected ? cs.primaryContainer : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(
          color: selected ? cs.primary : cs.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: RadioListTile<SummaryModel>(
        value: model,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: AppSpace.xxs,
        ),
        title: Wrap(
          spacing: AppSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            if (recommended)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.xs,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: cs.secondaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                ),
                child: Text(
                  'Recommended',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: cs.onSecondaryContainer,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text('About $detail'),
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow({
    required this.icon,
    required this.text,
    required this.color,
    super.key,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Icon(icon, size: 18, color: color)),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class FileProgress extends StatelessWidget {
  const FileProgress({required this.item, super.key});

  final DownloadItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final done = item.status == DownloadStatus.done;
    final percent = done ? 100 : progressPercent(item.received, item.total);
    final detail = switch (item.status) {
      DownloadStatus.pending => 'Waiting',
      DownloadStatus.running => formatProgress(item.received, item.total),
      DownloadStatus.done => 'Done',
      DownloadStatus.failed => 'Stopped at ${formatModelSize(item.received)}',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.label, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpace.xxs),
          Text(
            detail,
            style: theme.textTheme.bodySmall?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Semantics(
            label: item.label,
            value: '$percent percent',
            child: ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.chip),
                child: LinearProgressIndicator(
                  key: Key('first-run-progress-${item.id}'),
                  minHeight: 8,
                  value: done ? 1 : percent / 100,
                  color: item.status == DownloadStatus.failed
                      ? cs.error
                      : cs.primary,
                  backgroundColor: cs.surfaceContainerHighest,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// 4. Microphone ------------------------------------------------------------
