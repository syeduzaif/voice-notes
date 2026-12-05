import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/error_card.dart';
import '../../core/widgets/error_copy.dart';
import '../../core/widgets/on_device_cue.dart';
import '../summarization/summarizer.dart';
import '../transcription/model_downloader.dart' show ModelDownloadFailure;
import 'first_run_controller.dart';

const _stepCount = 4;

/// The one-time welcome flow (screens.md section 1): welcome, summary model
/// choice, downloads and the microphone explanation. [onDone] is called once
/// the first-run flag is saved and the notes list should take over.
class FirstRunPage extends ConsumerWidget {
  const FirstRunPage({required this.onDone, super.key});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = ref.watch(firstRunControllerProvider.select((s) => s.step));

    ref.listen(firstRunControllerProvider.select((s) => s.finished), (_, done) {
      if (done) onDone();
    });
    ref.listen(firstRunControllerProvider.select((s) => s.cancelled), (_, c) {
      if (!c) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cancelled. No partial file is kept.')),
      );
      ref.read(firstRunControllerProvider.notifier).acknowledgeCancelled();
    });

    final body = switch (step) {
      FirstRunStep.welcome => const _Welcome(),
      FirstRunStep.choice => const _Choice(),
      FirstRunStep.download => const _Download(),
      FirstRunStep.microphone => const _Microphone(),
    };

    return Scaffold(
      key: const Key('first-run'),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpace.maxReadingWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StepIndicator(index: step.index + 1),
                Expanded(child: body),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final label = 'Step $index of $_stepCount';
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
            for (var i = 1; i <= _stepCount; i++)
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

/// A scrolling body with a footer that stays pinned (and visible at 200% text).
class _StepLayout extends StatelessWidget {
  const _StepLayout({required this.content, required this.footer});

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

const _bigButton = ButtonStyle(
  minimumSize: WidgetStatePropertyAll(Size.fromHeight(56)),
);

const _smallTarget = ButtonStyle(
  minimumSize: WidgetStatePropertyAll(Size.fromHeight(AppSpace.minTarget)),
);

// 1. Welcome ---------------------------------------------------------------

class _Welcome extends ConsumerWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return _StepLayout(
      content: [
        const SizedBox(height: AppSpace.lg),
        ExcludeSemantics(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: cs.primary,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.mic, size: 30, color: cs.onPrimary),
                const SizedBox(height: 2),
                for (final w in const [22.0, 28.0, 18.0])
                  Container(
                    width: w,
                    height: 2,
                    margin: const EdgeInsets.only(top: 2),
                    color: cs.onPrimary,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Text(
          'Notes you speak, kept on your phone',
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: AppSpace.lg),
        const _Promise(
          icon: Icons.smartphone,
          text:
              'Recording, transcription and summaries all happen on this '
              'device.',
        ),
        const _Promise(
          icon: Icons.lock_outline,
          text:
              'No account, no ads, no tracking. No note content leaves your '
              'phone.',
        ),
        const _Promise(
          icon: Icons.cloud_download_outlined,
          text:
              'One download: speech and summary models, from huggingface.co. '
              'You choose when.',
        ),
      ],
      footer: [
        FilledButton(
          key: const Key('first-run-continue'),
          style: _bigButton,
          onPressed: ref.read(firstRunControllerProvider.notifier).next,
          child: const Text('Continue'),
        ),
      ],
    );
  }
}

class _Promise extends StatelessWidget {
  const _Promise({required this.icon, required this.text});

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

// 2. Model choice ----------------------------------------------------------

class _Choice extends ConsumerWidget {
  const _Choice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final state = ref.watch(firstRunControllerProvider);
    final controller = ref.read(firstRunControllerProvider.notifier);
    return _StepLayout(
      content: [
        Text('Choose summary quality', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpace.xs),
        Text(
          'The speech model (about '
          '${formatModelSize(kSpeechModelApproxBytes)}) is always downloaded. '
          'The summary model is the larger one.',
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: AppSpace.md),
        RadioGroup<SummaryModel>(
          groupValue: state.summaryModel,
          onChanged: (v) {
            if (v != null) controller.choose(v);
          },
          child: Column(
            children: [
              _ModelCard(
                key: const Key('first-run-model-better'),
                model: SummaryModel.qwen15,
                selected: state.summaryModel == SummaryModel.qwen15,
                title: 'Better summaries',
                detail:
                    '${formatModelSize(SummaryModel.qwen15.bytes)}. Slower, '
                    'more accurate.',
                recommended: true,
              ),
              const SizedBox(height: AppSpace.xs),
              _ModelCard(
                key: const Key('first-run-model-quick'),
                model: SummaryModel.qwen05,
                selected: state.summaryModel == SummaryModel.qwen05,
                title: 'Faster summaries',
                detail:
                    '${formatModelSize(SummaryModel.qwen05.bytes)}. Smaller '
                    'and quicker, less detailed.',
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        _InfoRow(
          icon: Icons.info_outline,
          text:
              'Downloads come from huggingface.co, which can see your IP '
              'address. No note content is ever sent.',
          color: cs.onSurfaceVariant,
        ),
        const SizedBox(height: AppSpace.xs),
        _InfoRow(
          icon: Icons.info_outline,
          text: 'A large download. Use Wi-Fi if you can.',
          color: cs.onSurfaceVariant,
        ),
        const SizedBox(height: AppSpace.md),
        const OnDeviceCue(text: 'Everything runs on this device'),
      ],
      footer: [
        FilledButton(
          key: const Key('first-run-download'),
          style: _bigButton,
          onPressed: controller.startDownload,
          child: Text('Download ${formatModelSize(state.totalBytes)}'),
        ),
        const SizedBox(height: AppSpace.xs),
        TextButton(
          key: const Key('first-run-skip'),
          style: _smallTarget,
          onPressed: controller.skip,
          child: const Text('Skip, set up later'),
        ),
      ],
    );
  }
}

class _ModelCard extends StatelessWidget {
  const _ModelCard({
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text, required this.color});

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

// 3. Download progress -----------------------------------------------------

class _Download extends ConsumerStatefulWidget {
  const _Download();

  @override
  ConsumerState<_Download> createState() => _DownloadState();
}

class _DownloadState extends ConsumerState<_Download> {
  Timer? _advance;

  @override
  void initState() {
    super.initState();
    // Files that were already on the phone finish before the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(firstRunControllerProvider).allDone) {
        _maybeAdvance(true);
      }
    });
  }

  @override
  void dispose() {
    _advance?.cancel();
    super.dispose();
  }

  void _maybeAdvance(bool allDone) {
    if (!allDone) return;
    final controller = ref.read(firstRunControllerProvider.notifier);
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.downloadsAcknowledged();
    } else {
      _advance = Timer(
        const Duration(milliseconds: 600),
        controller.downloadsAcknowledged,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(firstRunControllerProvider);
    final controller = ref.read(firstRunControllerProvider.notifier);
    ref.listen(firstRunControllerProvider.select((s) => s.allDone), (_, done) {
      _maybeAdvance(done);
    });
    final failedItem = state.items
        .where((i) => i.status == DownloadStatus.failed)
        .firstOrNull;
    return _StepLayout(
      content: [
        Text('Downloading models', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpace.md),
        for (final item in state.items) _FileProgress(item: item),
        Text(
          'Do not close the app. You can leave this screen on. If the app '
          'closes, the current file starts over.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (failedItem != null) ...[
          const SizedBox(height: AppSpace.md),
          Builder(
            builder: (_) {
              final copy = downloadErrorCopy(state);
              final storage =
                  failedItem.failure == ModelDownloadFailure.storage;
              final canShrink =
                  storage && state.summaryModel != SummaryModel.qwen05;
              return KeyedSubtree(
                key: const Key('first-run-error'),
                child: ErrorCard.copy(
                  copy,
                  actions: [
                    TextButton(
                      key: const Key('first-run-retry'),
                      onPressed: controller.retry,
                      child: const Text('Retry'),
                    ),
                    if (canShrink)
                      TextButton(
                        key: const Key('first-run-choose-smaller'),
                        onPressed: controller.chooseSmallerModel,
                        child: const Text('Choose faster summaries'),
                      ),
                    TextButton(
                      key: const Key('first-run-continue-without'),
                      onPressed: controller.continueWithout,
                      child: const Text('Continue without it'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
      footer: [
        if (!state.allDone)
          OutlinedButton(
            key: const Key('first-run-cancel'),
            style: _smallTarget,
            onPressed: controller.cancel,
            child: const Text('Cancel'),
          ),
      ],
    );
  }
}

class _FileProgress extends StatelessWidget {
  const _FileProgress({required this.item});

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

class _Microphone extends ConsumerWidget {
  const _Microphone();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final denied = ref.watch(
      firstRunControllerProvider.select((s) => s.micDenied),
    );
    final controller = ref.read(firstRunControllerProvider.notifier);
    return _StepLayout(
      content: [
        const SizedBox(height: AppSpace.lg),
        Center(
          child: ExcludeSemantics(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.mic, size: 32, color: cs.onPrimaryContainer),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Text('Allow the microphone', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpace.xs),
        Text(
          'Voice Notes needs the microphone to record. Audio stays on this '
          'device.',
          style: theme.textTheme.bodyLarge,
        ),
        if (denied) ...[
          const SizedBox(height: AppSpace.md),
          KeyedSubtree(
            key: const Key('first-run-mic-denied'),
            child: ErrorCard.copy(ErrorCopies.micOff, icon: Icons.mic_off),
          ),
        ],
      ],
      footer: denied
          ? [
              FilledButton(
                key: const Key('first-run-mic-continue'),
                style: _bigButton,
                onPressed: controller.skipMicrophone,
                child: const Text('Continue'),
              ),
            ]
          : [
              FilledButton(
                key: const Key('first-run-mic-allow'),
                style: _bigButton,
                onPressed: controller.allowMicrophone,
                child: const Text('Allow microphone'),
              ),
              const SizedBox(height: AppSpace.xs),
              TextButton(
                key: const Key('first-run-mic-not-now'),
                style: _smallTarget,
                onPressed: controller.skipMicrophone,
                child: const Text('Not now'),
              ),
            ],
    );
  }
}
