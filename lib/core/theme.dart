import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Dark theme with a violet seed and the Cairo font (good Arabic glyphs).
ThemeData buildAppTheme() {
  const background = Color(0xFF0E0E14);
  const cardColor = Color(0xFF171722);

  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7C4DFF),
    brightness: Brightness.dark,
  ).copyWith(
    surface: background,
    surfaceContainerLow: cardColor, // default Card colour in Material 3
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
  );

  return base.copyWith(
    textTheme: GoogleFonts.cairoTextTheme(base.textTheme),
    appBarTheme: const AppBarTheme(
      centerTitle: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
  );
}
