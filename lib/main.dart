import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'features/first_run/first_run_controller.dart';
import 'features/notes/notes_providers.dart';
import 'features/settings/settings_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  unawaited(cleanStaleModelParts());
  // Read the saved theme before the first frame so a dark-mode user does not
  // see a light flash.
  final (_, firstRun) = await (
    container.read(settingsProvider.notifier).loaded,
    firstRunPending(container.read(databaseProvider)),
  ).wait;
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: VoiceNotesApp(showFirstRun: firstRun),
    ),
  );
}
