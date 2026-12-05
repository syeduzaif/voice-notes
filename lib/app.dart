import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'features/first_run/first_run_page.dart';
import 'features/notes/ui/notes_page.dart';
import 'features/settings/settings_providers.dart';

class VoiceNotesApp extends ConsumerStatefulWidget {
  /// [showFirstRun] is decided before the first frame (see `main.dart`), so
  /// there is no flash of the notes list for a new user.
  const VoiceNotesApp({this.showFirstRun = false, super.key});

  final bool showFirstRun;

  @override
  ConsumerState<VoiceNotesApp> createState() => _VoiceNotesAppState();
}

class _VoiceNotesAppState extends ConsumerState<VoiceNotesApp> {
  late var _firstRun = widget.showFirstRun;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Voice Notes',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      // System by default (D-010); the Appearance setting overrides it.
      themeMode: ref.watch(settingsProvider.select((s) => s.themeMode)),
      home: _firstRun
          ? FirstRunPage(onDone: () => setState(() => _firstRun = false))
          : const NotesPage(),
    );
  }
}
