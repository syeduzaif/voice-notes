import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Centered icon, headline, body and an optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.headline,
    required this.body,
    this.action,
    super.key,
  });

  final IconData icon;
  final String headline;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: ExcludeSemantics(
                child: Icon(icon, size: 32, color: cs.onPrimaryContainer),
              ),
            ),
            const SizedBox(height: AppSpace.md),
            Text(
              headline,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: Text(
                body,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: AppSpace.lg),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
