import 'dart:developer' as developer;

/// Tiny tagged logger. Shows in `flutter run` and `adb logcat -s flutter`.
/// Never pass note text or transcripts here: log sizes, paths and timings only.
void logd(String tag, String message) {
  developer.log(message, name: tag);
  // ignore: avoid_print
  print('[$tag] $message');
}

void loge(String tag, String message, Object error, StackTrace stack) {
  developer.log(message, name: tag, error: error, stackTrace: stack);
  // ignore: avoid_print
  print('[$tag] ERROR $message: $error\n$stack');
}
