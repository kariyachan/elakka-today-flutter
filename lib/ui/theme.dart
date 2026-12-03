import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Colour tokens (light and dark): a cardamom-green version of the website's palette.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.ink,
    required this.body,
    required this.muted,
    required this.faint,
    required this.line,
    required this.lineStrong,
    required this.page,
    required this.surface,
    required this.accent,
    required this.accentSoft,
    required this.up,
    required this.upSoft,
    required this.down,
    required this.downSoft,
    required this.leaf,
    required this.leafSoft,
  });

  final Color ink, body, muted, faint, line, lineStrong, page, surface, accent, accentSoft, up, upSoft, down, downSoft, leaf, leafSoft;

  // Cardamom palette: olive pod green for the accent, a soft green-cream page and
  // green-tinted lines and text. 'up' stays a brighter emerald and 'down' red, so price
  // moves never look like the accent colour.
  static const light = Palette(
    ink: Color(0xFF1F2A1C),
    body: Color(0xFF3B4737),
    muted: Color(0xFF768272),
    faint: Color(0xFFB2BCAA),
    line: Color(0xFFE3EADB),
    lineStrong: Color(0xFFD0DAC4),
    page: Color(0xFFF4F8EE),
    surface: Color(0xFFFFFFFF),
    accent: Color(0xFF4E7D2E),
    accentSoft: Color(0xFFE9F2DC),
    up: Color(0xFF14955A),
    upSoft: Color(0xFFE3F4EA),
    down: Color(0xFFD14B47),
    downSoft: Color(0xFFFBEDEC),
    leaf: Color(0xFF3F8A4B),
    leafSoft: Color(0xFFE4F0DA),
  );

  static const dark = Palette(
    ink: Color(0xFFE6EDE0),
    body: Color(0xFFC0CBB9),
    muted: Color(0xFF8C9886),
    faint: Color(0xFF5B6756),
    line: Color(0xFF243021),
    lineStrong: Color(0xFF33412E),
    page: Color(0xFF0E140C),
    surface: Color(0xFF151D13),
    accent: Color(0xFFA6D36E),
    accentSoft: Color(0xFF233220),
    up: Color(0xFF3FD18F),
    upSoft: Color(0xFF12291C),
    down: Color(0xFFF0716C),
    downSoft: Color(0xFF341B1A),
    leaf: Color(0xFF7BC47F),
    leafSoft: Color(0xFF1C2B1B),
  );

  /// Green for up, red for down, body colour for no change.
  Color tone(double? v) => v == null || v == 0 ? body : (v > 0 ? up : down);

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) => t < 0.5 || other is! Palette ? this : other;
}

extension PaletteContext on BuildContext {
  Palette get c => Theme.of(this).extension<Palette>()!;
}

ThemeData buildTheme(Brightness brightness) {
  final p = brightness == Brightness.dark ? Palette.dark : Palette.light;
  final scheme = ColorScheme.fromSeed(seedColor: p.accent, brightness: brightness).copyWith(
    primary: p.accent,
    surface: p.surface,
    onSurface: p.ink,
    error: p.down,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness);
  return base.copyWith(
    scaffoldBackgroundColor: p.page,
    extensions: [p],
    appBarTheme: AppBarTheme(
      backgroundColor: p.surface,
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: systemBarsFor(brightness),
    ),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6), side: BorderSide(color: p.line)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      hintStyle: TextStyle(color: p.faint),
      isDense: true,
      filled: true,
      fillColor: p.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: BorderSide(color: p.lineStrong)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: BorderSide(color: p.lineStrong)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: BorderSide(color: p.accent, width: 1.5)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: BorderSide(color: p.down)),
    ),
    textTheme: base.textTheme.apply(bodyColor: p.body, displayColor: p.ink),
  );
}

/// Phone status bar and navigation bar: transparent, with dark icons on the light theme
/// and light icons on the dark theme (the app draws its own background behind them).
SystemUiOverlayStyle systemBarsFor(Brightness brightness) =>
    (brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
    );
