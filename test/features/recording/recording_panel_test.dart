import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/theme/app_theme.dart';
import 'package:voice_notes_local/features/recording/ui/recording_panel.dart';

void main() {
  test('formatElapsed', () {
    expect(formatElapsed(Duration.zero), '0:00');
    expect(formatElapsed(const Duration(seconds: 7)), '0:07');
    expect(formatElapsed(const Duration(minutes: 12, seconds: 3)), '12:03');
    expect(
      formatElapsed(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1:02:03',
    );
  });

  Future<void> show(WidgetTester tester, VoidCallback onStop) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(body: RecordingPanel(onStop: onStop)),
        ),
      );

  testWidgets('shows the timer, ticks and calls onStop', (tester) async {
    var stopped = 0;
    await show(tester, () => stopped++);
    expect(find.text('Recording on this device'), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const Key('recording-timer')), findsOneWidget);
    await tester.tap(find.byKey(const Key('recording-stop')));
    expect(stopped, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Stop button is red and at least 48 dp tall', (tester) async {
    await show(tester, () {});
    final size = tester.getSize(find.byKey(const Key('recording-stop')));
    expect(size.height, greaterThanOrEqualTo(48));
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('recording-stop')),
    );
    final bg = button.style!.backgroundColor!.resolve({});
    expect(bg, darkScheme.error);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('does not crash at 200% text scale', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: RecordingPanel(onStop: () {})),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
