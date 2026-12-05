import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Hands plain text to the system share sheet. The user picks the target app.
/// No network call is made by the app; a provider so tests can replace it.
typedef TextSharer = Future<void> Function(String text, {String? subject});

final textSharerProvider = Provider<TextSharer>(
  (ref) =>
      (text, {subject}) =>
          SharePlus.instance.share(ShareParams(text: text, subject: subject)),
);
