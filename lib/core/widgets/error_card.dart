import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Inline failure card. Never pass raw exception text or file paths.
class ErrorCard extends StatelessWidget {
  const ErrorCard({
    required this.title,
    required this.message,
    this.actions = const [],
    super.key,
  });

  final String title;
  final String message;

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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, color: cs.onErrorContainer),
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
