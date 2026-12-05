import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/first_run/first_run_controller.dart';
import 'startup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  unawaited(cleanStaleModelParts());
  // Read the saved theme before the first frame so a dark-mode user does not
  // see a light flash.
  final firstRun = await loadStartupState(container);
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: StartupGate(
        initial: firstRun,
        load: () => loadStartupState(container),
      ),
    ),
  );
}
