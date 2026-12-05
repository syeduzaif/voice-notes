import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/features/notes/title_edit.dart';

void main() {
  test('normalize trims and turns line breaks into spaces', () {
    expect(normalizeTitle('  Weekly\r\nplan\n'), 'Weekly plan');
    expect(normalizeTitle('a\nb'), 'a b');
    expect(normalizeTitle(' \n\t '), '');
  });

  test('empty and whitespace titles are allowed (they clear the title)', () {
    expect(titleEditProblem(''), isNull);
    expect(titleEditProblem('   '), isNull);
  });

  test('100 characters fit, 101 do not', () {
    expect(titleEditProblem('a' * 100), isNull);
    expect(titleEditProblem('a' * 101), titleTooLongMessage);
    expect(titleTooLongMessage, 'Titles can be up to 100 characters');
  });

  test('surrounding whitespace does not count toward the limit', () {
    expect(titleEditProblem('  ${'a' * 100}  '), isNull);
  });

  test('titleChanged compares the normalized text', () {
    expect(titleChanged(stored: 'Plan', text: ' Plan\n'), isFalse);
    expect(titleChanged(stored: '', text: '   '), isFalse);
    expect(titleChanged(stored: 'Plan', text: ''), isTrue);
  });

  test('Urdu titles are kept as typed', () {
    expect(
      normalizeTitle(' \u062F\u0648\u062F\u06BE '),
      '\u062F\u0648\u062F\u06BE',
    );
  });
}
