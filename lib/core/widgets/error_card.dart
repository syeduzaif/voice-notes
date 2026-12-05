import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'error_copy.dart';

/// Inline failure card, the one place failures are shown (screens.md 11).
///
/// Never pass raw exception text or file paths: use [ErrorCard.copy] with a
/// fixed [ErrorCopy]. The title and message are one live region, so a screen
/// reader announces them when the card appears; the actions stay separate,
/// focusable buttons.
class ErrorCard extends StatelessWidget {
  const ErrorCard({
    required this.title,
    required this.message,
    this.actions = const [],
    this.icon = Icons.error_outline,
    super.key,
  });

  /// A card for a fixed copy entry. Its key defaults to `error-<copy.id>` so
  /// widget tests can find the specific failure.
  ErrorCard.copy(
    ErrorCopy copy, {
    this.actions = const [],
    this.icon = Icons.error_outline,
    Key? key,
  }) : title = copy.title,
       message = copy.message,
       super(key: key ?? ValueKey('error-${copy.id}'));

  final String title;
  final String message;
  final IconData icon;

  /// Usually `TextButton`s; they are tinted `onErrorContainer` here.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Card(
      color: cs.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          // Shrink to the content: inside a dialog the available height is
          // bounded, and a Column would otherwise stretch to fill all of it.
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              container: true,
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Icon(icon, color: cs.onErrorContainer),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: Text(
                          title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: cs.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xxs),
                  Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: cs.onErrorContainer,
                    ),
                  ),
                ],
              ),
            ),
            if (actions.isNotEmpty)
              Theme(
                data: theme.copyWith(
                  textButtonTheme: TextButtonThemeData(
                    style: TextButton.styleFrom(
                      foregroundColor: cs.onErrorContainer,
                      minimumSize: const Size(64, AppSpace.minTarget),
                      // Line the label up with the message above it.
                      padding: const EdgeInsetsDirectional.only(
                        end: AppSpace.sm,
                      ),
                      alignment: AlignmentDirectional.centerStart,
                    ),
                  ),
                ),
                child: Wrap(spacing: AppSpace.xs, children: actions),
              ),
          ],
        ),
      ),
    );
  }
}

/// A failure that needs only an acknowledgement (backup errors): the same
/// card inside a dialog with one button. Completes with true when the button
/// was pressed (the "Try again" case) and false when dismissed.
Future<bool> showErrorDialog(
  BuildContext context,
  ErrorCopy copy, {
  String actionLabel = 'OK',
}) async {
  final pressed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(
        AppSpace.sm,
        AppSpace.md,
        AppSpace.sm,
        0,
      ),
      content: ErrorCard.copy(copy),
      actions: [
        TextButton(
          key: const Key('error-dialog-ok'),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(actionLabel),
        ),
      ],
    ),
  );
  return pressed ?? false;
}
