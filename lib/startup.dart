import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/db/app_database.dart';
import 'core/log.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/error_card.dart';
import 'core/widgets/error_copy.dart';
import 'features/first_run/first_run_controller.dart';
import 'features/notes/notes_providers.dart';
import 'features/settings/settings_providers.dart';

/// True when the notes database can be read. A failure is logged on the device
/// only and never touches the data (nothing is deleted or recreated).
Future<bool> databaseOpens(AppDatabase db) async {
  try {
    await db.customSelect('SELECT 1').get();
    return true;
  } catch (e, st) {
    loge('startup', 'database did not open', e, st);
    return false;
  }
}

/// App start: loads the saved settings and decides on first run. Returns
/// null when the database cannot be opened, else whether first run is due.
Future<bool?> loadStartupState(ProviderContainer container) async {
  final db = container.read(databaseProvider);
  final (opens, _, firstRun) = await (
    databaseOpens(db),
    container.read(settingsProvider.notifier).loaded,
    firstRunPending(db),
  ).wait;
  return opens ? firstRun : null;
}

/// Shows the app, or the "Could not open your notes" card with Retry when the
/// database failed to open (screens.md 11).
class StartupGate extends StatefulWidget {
  const StartupGate({required this.initial, required this.load, super.key});

  /// Result of the first [load] (null: the database did not open).
  final bool? initial;

  /// Runs the start-up checks again for Retry.
  final Future<bool?> Function() load;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  late bool? _firstRun = widget.initial;
  var _retrying = false;

  Future<void> _retry() async {
    setState(() => _retrying = true);
    final result = await widget.load();
    if (mounted) {
      setState(() {
        _firstRun = result;
        _retrying = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final firstRun = _firstRun;
    if (firstRun != null) return VoiceNotesApp(showFirstRun: firstRun);
    return MaterialApp(
      title: 'Voice Notes',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpace.maxReadingWidth,
                ),
                child: ErrorCard.copy(
                  ErrorCopies.databaseOpenFailed,
                  actions: [
                    TextButton(
                      key: const Key('startup-retry'),
                      onPressed: _retrying ? null : _retry,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
