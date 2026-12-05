import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Small, quiet privacy cue. Only use it where the claim is true (recording,
/// transcription, summary, search).
class OnDeviceCue extends StatelessWidget {
  const OnDeviceCue({this.text = 'On this device', super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.smartphone, size: 16, color: theme.colorScheme.primary),
        const SizedBox(width: AppSpace.xxs),
        Flexible(
          child: Text(
            text,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
