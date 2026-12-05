import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/theme/app_theme.dart';
import 'package:voice_notes_local/core/widgets/error_card.dart';
import 'package:voice_notes_local/core/widgets/error_copy.dart';

List<ErrorCopy> _allCopies() => [
  ErrorCopies.downloadFailed,
  ErrorCopies.offline,
  ErrorCopies.notEnoughSpace(1117320736, canChooseQuick: true),
  ErrorCopies.notEnoughSpace(77691713),
  ErrorCopies.micOff,
  ErrorCopies.recordingFailed,
  ErrorCopies.recordingNotSaved,
  ErrorCopies.transcriptionFailed,
  ErrorCopies.transcriptionEmpty,
  ErrorCopies.summaryFailed,
  ErrorCopies.notesLoadFailed,
  ErrorCopies.databaseOpenFailed,
  ErrorCopies.backupWrongPassphrase,
  ErrorCopies.backupCorrupted,
  ErrorCopies.backupTooNew,
  ErrorCopies.backupExportFailed,
  ErrorCopies.backupImportFailed,
  ErrorCopies.generic,
];

void main() {
  group('copy set', () {
    test('every entry is fixed human text: no exception or path text', () {
      for (final c in _allCopies()) {
        for (final t in [c.title, c.message]) {
          expect(t, isNotEmpty);
          expect(t, isNot(contains('Exception')));
          expect(t, isNot(contains('Error:')));
          expect(t, isNot(contains('/')), reason: 'no file paths: $t');
          expect(t, isNot(contains('#0')));
        }
      }
    });

    test('ids are unique per distinct failure', () {
      final ids = {
        for (final c in _allCopies().where((c) => c.id != 'not-enough-space'))
          c.id,
      };
      expect(ids, hasLength(_allCopies().length - 2));
    });

    test('storage copy names the size needed', () {
      expect(
        ErrorCopies.notEnoughSpace(1117320736 + 77691713).message,
        contains('about 1.1 GB free'),
      );
      expect(
        ErrorCopies.notEnoughSpace(491400032).message,
        contains('about 469 MB free'),
      );
      expect(
        ErrorCopies.notEnoughSpace(1, canChooseQuick: true).message,
        contains('faster, smaller model'),
      );
    });

    test('offline never promises speed or availability', () {
      final m = ErrorCopies.offline.message.toLowerCase();
      expect(m, isNot(contains('fast')));
      expect(m, isNot(contains('always')));
      expect(m, contains('your notes still work'));
    });

    test('the microphone card says how to enable it in system settings', () {
      expect(ErrorCopies.micOff.message, contains('Settings'));
      expect(ErrorCopies.micOff.message, contains('Microphone'));
      expect(ErrorCopies.micOff.message, contains('never leaves this device'));
    });

    test('formatSize', () {
      expect(formatSize(0), '0 MB');
      expect(formatSize(1024 * 1024 * 470), '470 MB');
      expect(formatSize(1024 * 1024 * 1024), '1.0 GB');
    });
  });

  group('ErrorCard', () {
    Widget host(Widget child, {ThemeData? theme}) => MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(body: child),
    );

    testWidgets('copy card shows title, message, keyed by its id', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          ErrorCard.copy(
            ErrorCopies.transcriptionFailed,
            actions: [TextButton(onPressed: () {}, child: const Text('Retry'))],
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('error-transcription-failed')),
        findsOneWidget,
      );
      expect(find.text('Transcription failed'), findsOneWidget);
      expect(find.textContaining('Your recording is safe'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('title and message are one live region; buttons stay apart', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          ErrorCard.copy(
            ErrorCopies.offline,
            actions: [TextButton(onPressed: () {}, child: const Text('Retry'))],
          ),
        ),
      );
      final node = tester.getSemantics(
        find.bySemanticsLabel(RegExp(r'^You are offline[\s\S]*huggingface')),
      );
      expect(node.flagsCollection.isLiveRegion, isTrue);
      expect(find.bySemanticsLabel('Retry'), findsOneWidget);
      handle.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('actions are at least 48 dp high', (tester) async {
      await tester.pumpWidget(
        host(
          ErrorCard.copy(
            ErrorCopies.generic,
            actions: [TextButton(onPressed: () {}, child: const Text('Retry'))],
          ),
        ),
      );
      expect(
        tester.getSize(find.widgetWithText(TextButton, 'Retry')).height,
        greaterThanOrEqualTo(48),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('200% text and dark theme do not overflow', (tester) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 640),
            textScaler: TextScaler.linear(2),
          ),
          child: host(
            ErrorCard.copy(
              ErrorCopies.micOff,
              actions: [
                TextButton(
                  onPressed: () {},
                  child: const Text('Allow microphone'),
                ),
                TextButton(onPressed: () {}, child: const Text('Close')),
              ],
            ),
            theme: AppTheme.dark,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('error dialog: same card, OK returns true, dismiss false', (
      tester,
    ) async {
      bool? result;
      await tester.pumpWidget(
        host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await showErrorDialog(
                context,
                ErrorCopies.backupWrongPassphrase,
                actionLabel: 'Try again',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('error-backup-wrong-passphrase')),
        findsOneWidget,
      );
      // The card hugs its text. It once stretched to fill the whole dialog.
      expect(
        tester
            .getSize(
              find.byKey(const ValueKey('error-backup-wrong-passphrase')),
            )
            .height,
        lessThan(200),
      );
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(result, isTrue);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(2, 2)); // barrier
      await tester.pumpAndSettle();
      expect(result, isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
