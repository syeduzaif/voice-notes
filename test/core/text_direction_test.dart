import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/text_direction.dart';

void main() {
  test('Urdu text is right-to-left', () {
    expect(contentDirection('کل دودھ خریدنا ہے'), TextDirection.rtl);
  });

  test('English and empty text inherit the surrounding direction', () {
    expect(contentDirection('Buy milk'), isNull);
    expect(contentDirection(''), isNull);
    expect(contentDirection('123 ...'), isNull);
  });

  test('the first letter decides, digits and marks are skipped', () {
    expect(contentDirection('1. کل'), TextDirection.rtl);
    expect(contentDirection('Call دودھ'), isNull);
  });

  test('hasArabicScript finds Arabic script anywhere', () {
    expect(hasArabicScript('Call دودھ'), isTrue);
    expect(hasArabicScript('Call milk'), isFalse);
  });
}
