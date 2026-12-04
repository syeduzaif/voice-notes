import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/notes/ui/notes_page.dart';

class VoiceNotesApp extends StatelessWidget {
  const VoiceNotesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Voice Notes',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      // Feature 2 wires the user's Appearance choice here.
      themeMode: ThemeMode.system,
      home: const NotesPage(),
    );
  }
}
