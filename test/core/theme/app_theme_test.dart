import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/theme/app_theme.dart';

double _lin(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color c) =>
    0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b);

double contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  // Text pairs from docs/design/accessibility.md, needed 4.5:1.
  final textPairs =
      <String, (Color Function(ColorScheme), Color Function(ColorScheme))>{
        'onSurface on surface': ((c) => c.onSurface, (c) => c.surface),
        'onSurface on surfaceContainerLowest': (
          (c) => c.onSurface,
          (c) => c.surfaceContainerLowest,
        ),
        'onSurface on surfaceContainerLow': (
          (c) => c.onSurface,
          (c) => c.surfaceContainerLow,
        ),
        'onSurface on surfaceContainerHigh': (
          (c) => c.onSurface,
          (c) => c.surfaceContainerHigh,
        ),
        'onSurfaceVariant on surface': (
          (c) => c.onSurfaceVariant,
          (c) => c.surface,
        ),
        'onSurfaceVariant on surfaceContainerLow': (
          (c) => c.onSurfaceVariant,
          (c) => c.surfaceContainerLow,
        ),
        'onSurfaceVariant on surfaceContainerHigh': (
          (c) => c.onSurfaceVariant,
          (c) => c.surfaceContainerHigh,
        ),
        'primary on surface': ((c) => c.primary, (c) => c.surface),
        'primary on surfaceContainerLow': (
          (c) => c.primary,
          (c) => c.surfaceContainerLow,
        ),
        'onPrimary on primary': ((c) => c.onPrimary, (c) => c.primary),
        'onPrimaryContainer on primaryContainer': (
          (c) => c.onPrimaryContainer,
          (c) => c.primaryContainer,
        ),
        'onSecondaryContainer on secondaryContainer': (
          (c) => c.onSecondaryContainer,
          (c) => c.secondaryContainer,
        ),
        'onTertiaryContainer on tertiaryContainer': (
          (c) => c.onTertiaryContainer,
          (c) => c.tertiaryContainer,
        ),
        'tertiary on surface': ((c) => c.tertiary, (c) => c.surface),
        'error on surface': ((c) => c.error, (c) => c.surface),
        'error on surfaceContainerLow': (
          (c) => c.error,
          (c) => c.surfaceContainerLow,
        ),
        'onError on error': ((c) => c.onError, (c) => c.error),
        'onErrorContainer on errorContainer': (
          (c) => c.onErrorContainer,
          (c) => c.errorContainer,
        ),
        'onInverseSurface on inverseSurface': (
          (c) => c.onInverseSurface,
          (c) => c.inverseSurface,
        ),
      };

  for (final entry in {'light': lightScheme, 'dark': darkScheme}.entries) {
    group('${entry.key} scheme', () {
      for (final pair in textPairs.entries) {
        test('${pair.key} is at least 4.5:1', () {
          final (fg, bg) = pair.value;
          expect(
            contrast(fg(entry.value), bg(entry.value)),
            greaterThanOrEqualTo(4.5),
          );
        });
      }

      test('outline is at least 3:1 on surface (control borders)', () {
        expect(
          contrast(entry.value.outline, entry.value.surface),
          greaterThanOrEqualTo(3),
        );
      });
    });
  }

  test('contrast helper matches a known value (cream on teal, 7.25:1)', () {
    expect(
      contrast(const Color(0xFFFFF3E0), const Color(0xFF0E5A5E)),
      closeTo(7.25, 0.01),
    );
  });

  test('themes use the right brightness and the teal identity', () {
    expect(AppTheme.light.colorScheme.brightness, Brightness.light);
    expect(AppTheme.dark.colorScheme.brightness, Brightness.dark);
    expect(AppTheme.light.colorScheme.primary, const Color(0xFF0E5A5E));
    expect(AppTheme.light.useMaterial3, isTrue);
    expect(AppTheme.dark.scaffoldBackgroundColor, darkScheme.surface);
  });

  test('text theme follows the design scale', () {
    final t = AppTheme.light.textTheme;
    expect(t.bodyLarge!.fontSize, 17);
    expect(t.bodySmall!.fontSize, greaterThanOrEqualTo(12));
    expect(t.titleMedium!.fontWeight, FontWeight.w600);
    expect(t.displaySmall!.fontFeatures, isNotEmpty);
  });

  test('buttons keep a 48 dp minimum height', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final size = theme.filledButtonTheme.style!.minimumSize!.resolve({});
      expect(size!.height, AppSpace.minTarget);
    }
  });
}
