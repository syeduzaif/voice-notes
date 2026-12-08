import 'package:flutter/services.dart';

const _channel = MethodChannel('voice_notes/links');

/// Opens an https address in the user's browser through a small piece of
/// Android code (`MainActivity.kt`), not a link package: the privacy test
/// forbids those. Returns false when nothing could open it, so the caller can
/// offer to copy the address instead. Anything that is not https is refused.
Future<bool> openLink(String url) async {
  if (!url.startsWith('https://')) return false;
  try {
    return await _channel.invokeMethod<bool>('open', url) ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}
