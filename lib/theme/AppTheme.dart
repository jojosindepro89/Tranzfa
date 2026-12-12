import 'package:flutter/material.dart';

class AppTheme {
  // Royal Sapphire, Pitch-Black Obsidian & Crisp White Banking Palette
  static const Color tranzfaNavy = Color(0xFF020B20);
  static const Color tranzfaBlue = Color(0xFF0A468C);
  static const Color tranzfaCyan = Color(0xFF1668C4);
  static const Color sapphireGlow = Color(0xFF3B82F6);
  static const Color sapphireSoft = Color(0xFF60A5FA);
  static const Color tranzfaIce = Color(0xFFEAF0F8);

  static const Color emerald = Color(0xFF0A468C); // Royal Sapphire CTA anchor
  static const Color emeraldBright = Color(0xFF1668C4); // Sapphire highlight
  static const Color cobalt = Color(0xFF061636);
  static const Color cobaltBright = Color(0xFF0B2559);
  static const Color violet = Color(0xFF0D2E6B);
  static const Color violetBright = Color(0xFF0A468C);

  static const Color progressMint = Color(0xFF0A468C);
  static const Color progressBlue = Color(0xFF1668C4);
  static const Color progressViolet = Color(0xFF60A5FA);

  static const Color jade = Color(0xFF1F6E50); // Calm positive credit green
  static const Color gold = Color(0xFF1668C4); // Replaced gold with Royal Sapphire
  static const Color amber = Color(0xFF3B82F6); // Replaced warm amber with Cobalt Blue
  static const Color crimson = Color(0xFFC24141); // Balanced debit crimson

  // Dark Mode Canvas: Pitch Black & Brushed Metallic Obsidian with White & Sapphire Accents
  static const Color darkBg = Color(0xFF000000);
  static const Color darkBgMid = Color(0xFF000000);
  static const Color darkBgEnd = Color(0xFF000000);

  static const Color darkCard = Color(0xFF0A0B0D);
  static const Color darkCardMid = Color(0xFF101216);
  static const Color darkCardEnd = Color(0xFF15181E);

  static const Color darkSurface = Color(0xFF13151A);
  static const Color darkSurfaceMid = Color(0xFF181B22);
  static const Color darkSurfaceEnd = Color(0xFF1E222B);

  static const Color darkCardBorder = Color(0xFF232630);
  static const Color darkNavBorder = Color(0xFF2E323F);
  static const Color darkMetalBorder = Color(0xFF3E4352);
  static const Color darkTextPrimary = Color(0xFFF6F7F9);
  static const Color darkTextSecondary = Color(0xFF9AA1AF);
  static const Color darkTextAccent = Color(0xFFFFFFFF);
  static const Color darkProgressTrack = Color(0xFF1B1E26);

  // Light Mode Palette: Soft Sapphire Mist Ivory & Deep Sapphire Ink
  static const Color lightBg = Color(0xFFF4F6FA);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFEAF0F8);
  static const Color lightCardBorder = Color(0xFFD8E2F0);
  static const Color lightNavBorder = Color(0xFFC7D5E8);
  static const Color lightMetalBorder = Color(0xFFB3C5DE);
  static const Color lightTextPrimary = Color(0xFF081A38);
  static const Color lightTextSecondary = Color(0xFF51637D);
  static const Color lightTextAccent = Color(0xFF0A468C);
  static const Color lightProgressTrack = Color(0xFFE1E9F4);

  // Compatibility aliases preserved for existing modules
  static const Color obsidianBg = darkBg;
  static const Color darkEmeraldCard = darkCard;
  static const Color emeraldPrimary = emerald;
  static const Color emeraldAccent = emeraldBright;
  static const Color emeraldDark = darkSurface;
  static const Color goldPrimary = tranzfaCyan;
  static const Color orangePrimary = sapphireGlow;
  static const Color goldBorder = Color(0x3DFFFFFF);
  static const Color glassBorder = darkCardBorder;
  static const Color textSecondary = darkTextSecondary;
  static const Color textMuted = darkTextSecondary;

  // Deep Midnight Sapphire Wallet Panel Gradient (Light Mode hero panel)
  static const LinearGradient brandPanelGradient = LinearGradient(
    begin: Alignment(-0.85, -0.95),
    end: Alignment(0.92, 0.95),
    colors: [
      Color(0xFF020B20),
      Color(0xFF071E4A),
      Color(0xFF0D2F6E),
    ],
    stops: [0.0, 0.5, 1.0],
  );

  // Metallic Pitch-Black Titanium Panel Gradient (Dark Mode hero panel)
  static const LinearGradient darkMetalPanelGradient = LinearGradient(
    begin: Alignment(-0.85, -0.95),
    end: Alignment(0.92, 0.95),
    colors: [
      Color(0xFF030304),
      Color(0xFF0D0F13),
      Color(0xFF171A21),
    ],
    stops: [0.0, 0.52, 1.0],
  );

  // Matching Metallic Obsidian Icon Container Gradient
  static const LinearGradient darkIconGradient = LinearGradient(
    begin: Alignment(-0.85, -0.95),
    end: Alignment(0.92, 0.95),
    colors: [
      Color(0xFF040507),
      Color(0xFF101319),
      Color(0xFF1E232E),
    ],
    stops: [0.0, 0.52, 1.0],
  );

  // Royal Sapphire CTA Gradient
  static const LinearGradient brandButtonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF062E66),
      Color(0xFF0A4896),
      Color(0xFF1364BC),
    ],
    stops: [0.0, 0.48, 1.0],
  );

  static const LinearGradient brandProgressGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [progressMint, progressBlue, progressViolet],
    stops: [0.0, 0.5, 1.0],
  );

  static const LinearGradient darkCanvasGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [darkBg, darkBg],
  );

  static const LinearGradient darkSurfaceGradient = LinearGradient(
    begin: Alignment(-0.9, -0.85),
    end: Alignment(0.9, 0.9),
    colors: [darkCard, darkCardMid, darkCardEnd],
    stops: [0.0, 0.5, 1.0],
  );

  static const LinearGradient darkTileGradient = LinearGradient(
    begin: Alignment(-0.85, -0.75),
    end: Alignment(0.9, 0.9),
    colors: [darkSurface, darkSurfaceMid, darkSurfaceEnd],
    stops: [0.0, 0.5, 1.0],
  );

  static BoxDecoration glassBoxDecoration({
    BorderRadiusGeometry? borderRadius,
    Color? borderCol,
    Color? bgCol,
  }) {
    return BoxDecoration(
      color: bgCol,
      gradient: bgCol == null ? darkSurfaceGradient : null,
      borderRadius: borderRadius ?? BorderRadius.circular(20),
      border: Border.all(
        color: borderCol ?? darkCardBorder,
        width: 1,
      ),
    );
  }

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: lightBg,
      primaryColor: tranzfaBlue,
      fontFamily: 'Inter',
      colorScheme: const ColorScheme.light(
        primary: tranzfaBlue,
        secondary: tranzfaCyan,
        surface: lightCard,
        error: crimson,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: lightTextPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: lightBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: lightTextPrimary),
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          color: lightTextPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.36,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: tranzfaBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightCard,
        hintStyle: const TextStyle(
          fontFamily: 'Inter',
          color: lightTextSecondary,
          fontSize: 14,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: lightCardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: lightCardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: tranzfaBlue, width: 1.5),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: lightCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: lightCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: lightCardBorder),
        ),
      ),
      dividerColor: lightCardBorder,
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontFamily: 'Inter',
          color: lightTextPrimary,
          fontSize: 30,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.6,
        ),
        headlineMedium: TextStyle(
          fontFamily: 'Inter',
          color: lightTextPrimary,
          fontSize: 21,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.42,
        ),
        titleMedium: TextStyle(
          fontFamily: 'Inter',
          color: lightTextPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          fontFamily: 'Inter',
          color: lightTextPrimary,
          fontSize: 14,
        ),
        bodyMedium: TextStyle(
          fontFamily: 'Inter',
          color: lightTextSecondary,
          fontSize: 12,
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkBg,
      primaryColor: tranzfaCyan,
      fontFamily: 'Inter',
      colorScheme: const ColorScheme.dark(
        primary: tranzfaCyan,
        secondary: progressViolet,
        surface: darkCard,
        error: crimson,
        onPrimary: Colors.white,
        onSecondary: darkTextPrimary,
        onSurface: darkTextPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: darkTextPrimary),
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          color: darkTextPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.36,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: tranzfaBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkCard,
        hintStyle: const TextStyle(
          fontFamily: 'Inter',
          color: darkTextSecondary,
          fontSize: 14,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: darkCardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: darkCardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: tranzfaCyan, width: 1.5),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: darkCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: darkCardBorder),
        ),
      ),
      dividerColor: darkCardBorder,
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontFamily: 'Inter',
          color: darkTextPrimary,
          fontSize: 30,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.6,
        ),
        headlineMedium: TextStyle(
          fontFamily: 'Inter',
          color: darkTextPrimary,
          fontSize: 21,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.42,
        ),
        titleMedium: TextStyle(
          fontFamily: 'Inter',
          color: darkTextPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          fontFamily: 'Inter',
          color: darkTextPrimary,
          fontSize: 14,
        ),
        bodyMedium: TextStyle(
          fontFamily: 'Inter',
          color: darkTextSecondary,
          fontSize: 12,
        ),
      ),
    );
  }
}
