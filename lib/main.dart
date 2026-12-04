import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'features/settings/settings_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  // Read the saved theme before the first frame so a dark-mode user does not
  // see a light flash.
  await container.read(settingsProvider.notifier).loaded;
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const VoiceNotesApp(),
    ),
  );
}
