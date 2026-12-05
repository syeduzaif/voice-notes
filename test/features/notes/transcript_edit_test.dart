import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/notes/transcript_edit.dart';

void main() {
  test('normalize trims and unifies line breaks', () {
    expect(normalizeTranscript('  a\r\nb \n'), 'a\nb');
  });

  test('empty or blank text is a problem', () {
    expect(transcriptEditProblem(original: 'x', text: '   \n'), isNotNull);
  });

  test('text over the limit is a problem, at the limit is fine', () {
    expect(
      transcriptEditProblem(
        original: 'x',
        text: 'a' * (kMaxTranscriptChars + 1),
      ),
      isNotNull,
    );
    expect(
      transcriptEditProblem(original: 'x', text: 'a' * kMaxTranscriptChars),
      isNull,
    );
  });

  test('a stray space is not a change', () {
    expect(transcriptChanged(original: 'hello', text: 'hello '), isFalse);
    expect(transcriptChanged(original: 'hello', text: 'hello!'), isTrue);
  });

  group('decideTranscriptSave', () {
    test('whitespace-only text is refused with the empty-text message', () {
      final d = decideTranscriptSave(original: 'hello', text: ' \n\t ');
      expect(d, isA<TranscriptSaveRefused>());
      expect(
        (d as TranscriptSaveRefused).message,
        transcriptEditProblem(original: 'hello', text: ''),
      );
    });

    test('text that normalizes to the original is a quiet no-op', () {
      expect(
        decideTranscriptSave(original: 'hello', text: '  hello \r\n'),
        isA<TranscriptSaveUnchanged>(),
      );
    });

    test('a real change is written', () {
      expect(
        decideTranscriptSave(original: 'hello', text: 'hello there'),
        isA<TranscriptSaveWrite>(),
      );
    });
  });
}
