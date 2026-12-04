import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'features/notes/ui/notes_page.dart';
import 'features/settings/settings_providers.dart';

class VoiceNotesApp extends ConsumerWidget {
  const VoiceNotesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Voice Notes',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      // System by default (D-010); the Appearance setting overrides it.
      themeMode: ref.watch(settingsProvider.select((s) => s.themeMode)),
      home: const NotesPage(),
    );
  }
}
