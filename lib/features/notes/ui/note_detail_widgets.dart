import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/text_direction.dart';
import '../../../core/theme/app_theme.dart';
import '../../recording/playback_controller.dart';
import '../task_list.dart';
import '../transcript_edit.dart';

/// Building blocks of the note screen: section cards, the transcript editor,
/// task rows and the small status widgets.

class TranscriptEditor extends StatelessWidget {
  const TranscriptEditor({
    required this.controller,
    required this.original,
    required this.onCancel,
    required this.onSave,
    super.key,
  });

  final TextEditingController controller;
  final String original;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final decision = decideTranscriptSave(
          original: original,
          text: value.text,
        );
        final problem = decision is TranscriptSaveRefused
            ? decision.message
            : null;
        final canSave = decision is TranscriptSaveWrite;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('transcript-editor'),
              controller: controller,
              autofocus: true,
              minLines: 5,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [
                LengthLimitingTextInputFormatter(kMaxTranscriptChars),
              ],
              decoration: InputDecoration(errorText: problem, errorMaxLines: 3),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: onCancel, child: const Text('Cancel')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: canSave ? onSave : null,
                  child: const Text('Save'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// One task: checkbox at the start, the whole row is the hit target. Done
/// tasks are struck through (100 ms) in the muted text color.
class TaskRow extends StatelessWidget {
  const TaskRow({required this.task, required this.onChanged, super.key});

  final TaskItem task;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final base = theme.textTheme.bodyLarge!;
    final style = base.copyWith(
      color: task.done ? cs.onSurfaceVariant : cs.onSurface,
      decoration: task.done ? TextDecoration.lineThrough : TextDecoration.none,
      decorationColor: cs.onSurfaceVariant,
    );
    return Semantics(
      container: true,
      excludeSemantics: true,
      checked: task.done,
      label: '${task.text}, ${task.done ? 'done' : 'not done'}',
      onTap: () => onChanged(!task.done),
      // A right-to-left task (Urdu) puts its checkbox on the right, next to
      // the text, instead of leaving it across the card on the left.
      child: Directionality(
        textDirection:
            contentDirection(task.text) ?? Directionality.of(context),
        child: CheckboxListTile(
          value: task.done,
          onChanged: (v) => onChanged(v ?? !task.done),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          minVerticalPadding: AppSpace.xs,
          title: AnimatedDefaultTextStyle(
            style: style,
            duration: const Duration(milliseconds: 100),
            child: Text(task.text, textDirection: contentDirection(task.text)),
          ),
        ),
      ),
    );
  }
}

/// Selectable body text; Urdu (Arabic script) aligns right-to-left per content.
class BodyText extends StatelessWidget {
  const BodyText(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dir = contentDirection(text);
    return SelectableText(
      text,
      textAlign: TextAlign.start,
      textDirection: dir,
      style: theme.textTheme.bodyLarge?.copyWith(
        color: theme.colorScheme.onSurface,
        height: dir == TextDirection.rtl ? 1.8 : null,
      ),
    );
  }
}

class ProgressLine extends StatelessWidget {
  const ProgressLine(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        const SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
      ],
    );
  }
}

class ExperimentalBadge extends StatelessWidget {
  const ExperimentalBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.tertiaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.xs,
          vertical: AppSpace.xxs,
        ),
        child: Text(
          'Experimental',
          style: theme.textTheme.labelMedium?.copyWith(
            color: cs.onTertiaryContainer,
          ),
        ),
      ),
    );
  }
}

class AudioBar extends ConsumerWidget {
  const AudioBar({required this.path, super.key});
  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final playing = ref.watch(playbackControllerProvider) == path;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.xs,
          vertical: AppSpace.xxs,
        ),
        child: Row(
          children: [
            IconButton(
              tooltip: playing ? 'Stop' : 'Play',
              icon: Icon(playing ? Icons.stop : Icons.play_arrow),
              onPressed: () =>
                  ref.read(playbackControllerProvider.notifier).toggle(path),
            ),
            Text(
              'Recording',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    required this.heading,
    required this.child,
    this.trailing,
    this.badge,
    super.key,
  });

  final String heading;
  final Widget child;
  final Widget? trailing;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: AppSpace.xs,
                    runSpacing: AppSpace.xxs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          heading,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      ?badge,
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: AppSpace.xs),
            child,
          ],
        ),
      ),
    );
  }
}
