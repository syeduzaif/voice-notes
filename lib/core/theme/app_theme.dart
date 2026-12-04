import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The one place for colors, type, spacing and component themes. Screens read
/// everything from `Theme.of(context)` or the `App*` constants below; no
/// literal colors in widgets.
const ColorScheme lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF0E5A5E),
  onPrimary: Color(0xFFFFF3E0),
  primaryContainer: Color(0xFFCFE8E5),
  onPrimaryContainer: Color(0xFF00292C),
  secondary: Color(0xFF456562),
  onSecondary: Color(0xFFFFF8EE),
  secondaryContainer: Color(0xFFD9E6DF),
  onSecondaryContainer: Color(0xFF0A2523),
  tertiary: Color(0xFF8A4B0F),
  onTertiary: Color(0xFFFFF8EE),
  tertiaryContainer: Color(0xFFFFDCB8),
  onTertiaryContainer: Color(0xFF2D1500),
  error: Color(0xFFB3261E),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFF9DEDC),
  onErrorContainer: Color(0xFF410E0B),
  surface: Color(0xFFFFF8EE),
  onSurface: Color(0xFF1F1B15),
  onSurfaceVariant: Color(0xFF4B4538),
  surfaceContainerLowest: Color(0xFFFFFCF7),
  surfaceContainerLow: Color(0xFFFBF2E3),
  surfaceContainer: Color(0xFFF6EDDC),
  surfaceContainerHigh: Color(0xFFF0E7D5),
  surfaceContainerHighest: Color(0xFFEAE1CE),
  outline: Color(0xFF766F5F),
  outlineVariant: Color(0xFFD1C9B5),
  inverseSurface: Color(0xFF33302A),
  onInverseSurface: Color(0xFFF7EFE2),
  inversePrimary: Color(0xFF8FD0D2),
  scrim: Color(0xFF000000),
  shadow: Color(0xFF000000),
  surfaceTint: Color(0xFF0E5A5E),
);

const ColorScheme darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFF85CFD1),
  onPrimary: Color(0xFF00373A),
  primaryContainer: Color(0xFF0E5A5E),
  onPrimaryContainer: Color(0xFFCFF1F1),
  secondary: Color(0xFFA9CCC8),
  onSecondary: Color(0xFF0F3532),
  secondaryContainer: Color(0xFF2B4B48),
  onSecondaryContainer: Color(0xFFC5E8E4),
  tertiary: Color(0xFFF2BA83),
  onTertiary: Color(0xFF4A2800),
  tertiaryContainer: Color(0xFF6A3A05),
  onTertiaryContainer: Color(0xFFFFDCB8),
  error: Color(0xFFF2B8B5),
  onError: Color(0xFF601410),
  errorContainer: Color(0xFF8C1D18),
  onErrorContainer: Color(0xFFF9DEDC),
  surface: Color(0xFF101615),
  onSurface: Color(0xFFE8E2D4),
  onSurfaceVariant: Color(0xFFC3BDAE),
  surfaceContainerLowest: Color(0xFF0B1110),
  surfaceContainerLow: Color(0xFF161D1C),
  surfaceContainer: Color(0xFF1A2221),
  surfaceContainerHigh: Color(0xFF242C2B),
  surfaceContainerHighest: Color(0xFF2E3636),
  outline: Color(0xFF8D9089),
  outlineVariant: Color(0xFF3F4845),
  inverseSurface: Color(0xFFE8E2D4),
  onInverseSurface: Color(0xFF2B2A25),
  inversePrimary: Color(0xFF0E5A5E),
  scrim: Color(0xFF000000),
  shadow: Color(0xFF000000),
  surfaceTint: Color(0xFF85CFD1),
);

TextTheme appTextTheme(TextTheme base) => base.copyWith(
  displaySmall: base.displaySmall!.copyWith(
    fontSize: 48,
    height: 56 / 48,
    fontWeight: FontWeight.w300,
    fontFeatures: const [FontFeature.tabularFigures()],
  ),
  headlineSmall: base.headlineSmall!.copyWith(
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w600,
  ),
  titleLarge: base.titleLarge!.copyWith(
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w600,
  ),
  titleMedium: base.titleMedium!.copyWith(
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  ),
  titleSmall: base.titleSmall!.copyWith(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  ),
  bodyLarge: base.bodyLarge!.copyWith(fontSize: 17, height: 26 / 17),
  bodyMedium: base.bodyMedium!.copyWith(fontSize: 15, height: 22 / 15),
  bodySmall: base.bodySmall!.copyWith(fontSize: 13, height: 18 / 13),
  labelLarge: base.labelLarge!.copyWith(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  ),
  labelMedium: base.labelMedium!.copyWith(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.5,
  ),
);

abstract final class AppSpace {
  static const double xxs = 4,
      xs = 8,
      sm = 12,
      md = 16,
      lg = 24,
      xl = 32,
      xxl = 48;
  static const double pageGutter = 16;
  static const double minTarget = 48;
  static const double maxReadingWidth = 640;

  /// Bottom padding on scrollables so the FAB never hides the last row.
  static const double fabClearance = 96;
}

abstract final class AppRadius {
  static const double chip = 8, field = 12, card = 16, sheet = 28, dialog = 28;
}

abstract final class AppMotion {
  static const fast = Duration(milliseconds: 100);
  static const base = Duration(milliseconds: 200);
  static const slow = Duration(milliseconds: 300);
  static const curve = Curves.easeOutCubic;
  static const curveIn = Curves.easeInCubic;
}

abstract final class AppTheme {
  static final ThemeData light = _build(lightScheme);
  static final ThemeData dark = _build(darkScheme);

  static ThemeData _build(ColorScheme cs) {
    final text = appTextTheme(ThemeData(brightness: cs.brightness).textTheme);
    final isLight = cs.brightness == Brightness.light;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: color, width: width),
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      textTheme: text,
      scaffoldBackgroundColor: cs.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleLarge?.copyWith(color: cs.onSurface),
        systemOverlayStyle: isLight
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cs.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, AppSpace.minTarget),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, AppSpace.minTarget),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(64, AppSpace.minTarget),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: border(cs.outline),
        enabledBorder: border(cs.outline),
        focusedBorder: border(cs.primary, 2),
        errorBorder: border(cs.error),
        focusedErrorBorder: border(cs.error, 2),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cs.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
        ),
        titleTextStyle: text.titleLarge?.copyWith(color: cs.onSurface),
        contentTextStyle: text.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cs.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: cs.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(color: cs.onInverseSurface),
        actionTextColor: cs.inversePrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
      ),
      dividerTheme: DividerThemeData(color: cs.outlineVariant, space: 1),
    );
  }
}
