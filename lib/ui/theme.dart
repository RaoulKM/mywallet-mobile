import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// MyWallet design tokens (same values as the web app's globals.css), light and dark.
@immutable
class MW extends ThemeExtension<MW> {
  const MW({
    required this.forest,
    required this.forest2,
    required this.brand,
    required this.brandSoft,
    required this.gold,
    required this.goldSoft,
    required this.goldInk,
    required this.ink,
    required this.muted,
    required this.mist,
    required this.line,
    required this.field,
    required this.surface,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
    required this.dark,
  });

  final Color forest, forest2, brand, brandSoft, gold, goldSoft, goldInk, ink, muted, mist, line, field, surface, danger, dangerSoft, info, infoSoft;
  final bool dark;

  static const light = MW(
    forest: Color(0xFF0B4A2F),
    forest2: Color(0xFF13704A),
    brand: Color(0xFF2F7D55),
    brandSoft: Color(0xFFE5F0E9),
    gold: Color(0xFFB8E94A),
    goldSoft: Color(0xFFEEF7D6),
    goldInk: Color(0xFF4D6B12),
    ink: Color(0xFF14221B),
    muted: Color(0xFF5E6E66),
    mist: Color(0xFFCFE6D8),
    line: Color(0xFFE3E9E5),
    field: Color(0xFFF1F5F2),
    surface: Color(0xFFFFFFFF),
    danger: Color(0xFFC0392B),
    dangerSoft: Color(0xFFFDECEA),
    info: Color(0xFF2563A8),
    infoSoft: Color(0xFFE7EFFB),
    dark: false,
  );

  static const night = MW(
    forest: Color(0xFF0A3524),
    forest2: Color(0xFF13704A),
    brand: Color(0xFF5CB887),
    brandSoft: Color(0xFF16301F),
    gold: Color(0xFFB8E94A),
    goldSoft: Color(0xFF2B3517),
    goldInk: Color(0xFFD3F78F),
    ink: Color(0xFFE8F0EB),
    muted: Color(0xFF97A89E),
    mist: Color(0xFFCFE6D8),
    line: Color(0xFF223229),
    field: Color(0xFF16221B),
    surface: Color(0xFF111A15),
    danger: Color(0xFFFF8A7A),
    dangerSoft: Color(0xFF3A1714),
    info: Color(0xFF8FB6F5),
    infoSoft: Color(0xFF14243D),
    dark: true,
  );

  /// Screen background behind the white cards (v2 mockup).
  Color get ground => dark ? const Color(0xFF0B120E) : const Color(0xFFEEF2EF);

  /// Green gradient of the headers (v2 mockup).
  static const headerGradient = LinearGradient(
    begin: Alignment(-0.6, -1),
    end: Alignment(0.6, 1),
    colors: [Color(0xFF0B4A2F), Color(0xFF13704A), Color(0xFF2A9A62)],
    stops: [0, .6, 1],
  );

  static MW of(BuildContext context) => Theme.of(context).extension<MW>() ?? light;

  @override
  MW copyWith() => this;

  @override
  MW lerp(ThemeExtension<MW>? other, double t) => (other is MW && t > .5) ? other : this;
}

/// Manrope everywhere (v2 mockup), soft weights: 600 at most.
TextStyle display({double size = 16, FontWeight weight = FontWeight.w600, Color? color, double? height, double letter = -0.2}) => TextStyle(
    fontFamily: 'Manrope',
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letter,
    fontFeatures: const [FontFeature.tabularFigures()]);

ThemeData buildTheme(MW c) {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Manrope',
    brightness: c.dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: c.brand,
      brightness: c.dark ? Brightness.dark : Brightness.light,
      primary: c.brand,
      secondary: c.gold,
      surface: c.surface,
      error: c.danger,
    ),
    scaffoldBackgroundColor: c.ground,
    extensions: [c],
  );
  final text = base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink, fontFamily: 'Manrope');
  return base.copyWith(
    textTheme: text,
    dividerColor: c.line,
    splashFactory: InkSparkle.splashFactory,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.forest,
      contentTextStyle: const TextStyle(fontFamily: 'Manrope', color: Colors.white, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.brand : Colors.transparent),
      side: BorderSide(color: c.muted, width: 1.6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: c.surface,
      headerBackgroundColor: c.forest,
      headerForegroundColor: Colors.white,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
  );
}
