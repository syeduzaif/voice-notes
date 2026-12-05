import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_notes_local/core/theme/app_theme.dart';

/// Screenshots are only produced when `SCREENSHOTS=1`; otherwise every test in
/// `ui_screenshots_test.dart` is skipped so normal runs are unaffected.
final bool screenshotsEnabled = Platform.environment['SCREENSHOTS'] == '1';

/// Output folder (relative to the project root, where `flutter test` runs).
const String kShotDir = 'docs/design/actual';

/// Family name used for the Arabic-script fallback font (Urdu).
const String kUrduFamily = 'ShotUrdu';

/// True when an Arabic-script font was found and loaded, so Urdu text can be
/// judged in the PNGs. False means Urdu glyphs are drawn as boxes.
bool urduFontLoaded = false;

String _flutterRoot() {
  final env = Platform.environment['FLUTTER_ROOT'];
  if (env != null && env.isNotEmpty) return env;
  final which = Process.runSync('which', ['flutter']);
  final bin = (which.stdout as String).trim();
  // <sdk>/bin/flutter, possibly through a symlink (fvm).
  return File(bin)
      .resolveSymbolicLinksSync()
      .replaceFirst(RegExp(r'/bin/flutter$'), '');
}

Future<ByteData> _bytes(String path) async {
  final b = await File(path).readAsBytes();
  return ByteData.sublistView(Uint8List.fromList(b));
}

/// Loads Roboto, the Material icon font and (if present) an Urdu-capable font
/// so text and icons render as real glyphs instead of boxes.
Future<void> loadShotFonts() async {
  final fonts = '${_flutterRoot()}/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto')
    ..addFont(_bytes('$fonts/Roboto-Regular.ttf'))
    ..addFont(_bytes('$fonts/Roboto-Medium.ttf'))
    ..addFont(_bytes('$fonts/Roboto-Bold.ttf'))
    ..addFont(_bytes('$fonts/Roboto-Italic.ttf'));
  await roboto.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(_bytes('$fonts/MaterialIcons-Regular.otf'));
  await icons.load();

  for (final candidate in const [
    '/System/Library/Fonts/NotoNastaliq.ttc',
    '/System/Library/Fonts/SFArabic.ttf',
    '/System/Library/Fonts/GeezaPro.ttc',
  ]) {
    if (!File(candidate).existsSync()) continue;
    try {
      final urdu = FontLoader(kUrduFamily)..addFont(_bytes(candidate));
      await urdu.load();
      urduFontLoaded = true;
      break;
    } catch (_) {
      // Try the next one.
    }
  }
}

/// One rendering of a screen: theme, text scale and surface size (logical px).
class ShotVariant {
  const ShotVariant(
    this.suffix, {
    this.brightness = Brightness.light,
    this.textScale = 1,
    this.size = const Size(390, 844),
  });

  final String suffix;
  final Brightness brightness;
  final double textScale;
  final Size size;

  String get mode => brightness == Brightness.light ? 'light' : 'dark';
}

const lightV = ShotVariant('light');
const darkV = ShotVariant('dark', brightness: Brightness.dark);
const largeV = ShotVariant('light-large', textScale: 2);
const darkLargeV = ShotVariant(
  'dark-large',
  brightness: Brightness.dark,
  textScale: 2,
);
const smallV = ShotVariant('light-small', size: Size(360, 640));

ThemeData _themed(ThemeData base) => base.copyWith(
  textTheme: base.textTheme.apply(fontFamilyFallback: const [kUrduFamily]),
  primaryTextTheme: base.primaryTextTheme.apply(
    fontFamilyFallback: const [kUrduFamily],
  ),
);

final _boundary = GlobalKey();

/// Mounts [home] inside the real theme, a [ProviderScope] and a
/// [RepaintBoundary], on a phone-sized surface (device pixel ratio 2).
Future<void> pumpShot(
  WidgetTester tester,
  Widget home,
  ShotVariant v, {
  List<Override> overrides = const [],
  bool settle = true,
}) async {
  // flutter_test draws elevation shadows as hard black outlines by default;
  // turn that off so FABs, snackbars and sheets look like they do on a phone.
  debugDisableShadows = false;
  tester.view.physicalSize = v.size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _themed(AppTheme.light),
          darkTheme: _themed(AppTheme.dark),
          themeMode: v.brightness == Brightness.light
              ? ThemeMode.light
              : ThemeMode.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(v.textScale)),
            child: child!,
          ),
          home: home,
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // Screens with an endless animation (spinner, timer) never settle.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
  }
}

/// Writes the current frame to `docs/design/actual/<screen>-<suffix>.png`.
Future<void> capture(WidgetTester tester, String screen, ShotVariant v) async {
  // Let button/colour transitions (200 ms) finish before the frame is taken.
  await tester.pump(const Duration(milliseconds: 400));
  await tester.runAsync(() async {
    final render =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$kShotDir/$screen-${v.suffix}.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
  });
}

/// Removes the page and lets Drift's stream-cleanup timers fire.
Future<void> unmountShot(WidgetTester tester) async {
  debugDisableShadows = true; // restore the flutter_test default
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
}
