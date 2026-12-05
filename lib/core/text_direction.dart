import 'package:flutter/widgets.dart';

final _arabicScript = RegExp(r'[؀-ۿݐ-ݿࢠ-ࣿﭐ-﷿ﹰ-﻿]');
final _latin = RegExp('[A-Za-z]');

/// Right-to-left for text whose first letter is Arabic script (Urdu), else
/// null so the surrounding direction applies. The app chrome stays LTR.
TextDirection? contentDirection(String text) {
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    if (_arabicScript.hasMatch(ch)) return TextDirection.rtl;
    if (_latin.hasMatch(ch)) return null;
  }
  return null;
}

bool hasArabicScript(String text) => _arabicScript.hasMatch(text);
