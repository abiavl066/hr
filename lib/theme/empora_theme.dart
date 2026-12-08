import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class EmporaTheme {
  // ─── JCOP 360 HR BRAND COLOR PALETTE (DEEP MIDNIGHT NAVY & LIQUID GOLD) ───
  static const Color navyDeep = Color(0xFF07152B);
  static const Color navyMidnight = Color(0xFF0C2340);
  static const Color navyRoyal = Color(0xFF133863);
  static const Color navySapphire = Color(0xFF1A4980);

  static const Color goldLight = Color(0xFFF9DC7A);
  static const Color goldPrimary = Color(0xFFD4AF37);
  static const Color goldRich = Color(0xFFC59A30);
  static const Color goldDark = Color(0xFFA67C1E);

  // Re-mapped to unified luxury Midnight Navy & Sapphire palette (removes rainbow colors)
  static const Color magentaViolet = Color(0xFF0C2340); // Midnight Navy
  static const Color electricPurple = Color(0xFF133863); // Royal Navy
  static const Color royalBlue = Color(0xFF1E40AF); // Sapphire Blue
  static const Color luminousCyan = Color(0xFF0E2A54); // Deep Steel Navy

  // Pure white background & clean luxury surfaces
  static const Color bgWhite = Colors.transparent;
  static const Color bgDeep = Color(0xFFFFFFFF);
  static const Color bgSurface = Color(0xFFF8FAFC);

  static const Color bgCard = Color(0xFFFFFFFF);
  static const Color bgInput = Color(0xFFF8FAFC);
  static const Color borderSubtle = Color(0xFFE2E8F0);

  static const Color textPrimary = Color(0xFF07152B);
  static const Color textSecondary = Color(0xFF334155);
  static const Color textMuted = Color(0xFF64748B);

  static const Color successGreen = Color(0xFF0C2340);
  static const Color warningAmber = Color(0xFFC59A30);
  static const Color errorRose = Color(0xFF991B1B);

  static const LinearGradient bgSurface2 = LinearGradient(
    begin: Alignment(1.2136, -0.4911),
    end: Alignment(-1.5708, 0.6356),
    colors: [
      Color(0xFFBBDAFE),
      Color(0xFFDDE7FB),
      Color(0xFFE1EAFC),
      Color(0xFFFFFFFF),
      Color(0xFFE9F0FD),
      Color(0xFFDCE7FB),
      Color(0xFFFAFCFE),
      Color(0xFFC1DBF9),
      Color(0xFFCEDFF9),
    ],
    stops: [0.0, 0.0663, 0.1794, 0.2436, 0.3504, 0.6128, 0.6916, 0.9816, 1.0],
  );

  //back ground linear gradient

  // ─── STUNNING LIQUID GRADIENTS ─────────────────────────────────────────────
  // 1. Executive Midnight Navy Liquid Gradient (From "Sign In to Jcop360" Pill)
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF06152D), Color(0xFF0C2340), Color(0xFF133863)],
  );

  // 2. Gleaming Liquid Gold Gradient
  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [
      Color(0xFFF9DC7A),
      Color(0xFFD4AF37),
      Color(0xFFC59A30),
      Color(0xFFA67C1E),
    ],
    stops: [0.0, 0.40, 0.75, 1.0],
  );

  // 3. Signature Midnight Navy Button Gradient with Gold Rim  in loan management alterate the header like the image
  static const LinearGradient buttonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF06152D), Color(0xFF0C2340), Color(0xFF133863)],
  );
  static const LinearGradient buttonGradient2 = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF06152D), Color(0xFF0C2340), Color(0xFF133863)],
  );

  // 4. Executive Hero Card Liquid Gradient
  static const LinearGradient liquidHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF061429), // Deepest midnight navy
      Color(0xFF0C2340), // Rich corporate navy
      Color(0xFF133863), // Sapphire luster
    ],
    stops: [0.0, 0.55, 1.0],
  );

  // 5. Signature Liquid Gold Accent Border
  static Border get goldBorder => Border.all(
    color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
    width: 1.2,
  );

  static ThemeData get lightTheme => themeFor(isArabic: false);

  static ThemeData themeFor({bool isArabic = false}) {
    // Ultra-clean modern typography system:
    // Outfit for Headings / Display / Numbers, Plus Jakarta Sans for Body / Titles, Cairo for Arabic
    final baseTextTheme = ThemeData.light().textTheme;
    final TextTheme textTheme;
    if (isArabic) {
      textTheme = GoogleFonts.cairoTextTheme(baseTextTheme);
    } else {
      textTheme = GoogleFonts.plusJakartaSansTextTheme(baseTextTheme).copyWith(
        displayLarge: GoogleFonts.outfit(textStyle: baseTextTheme.displayLarge),
        displayMedium: GoogleFonts.outfit(
          textStyle: baseTextTheme.displayMedium,
        ),
        displaySmall: GoogleFonts.outfit(textStyle: baseTextTheme.displaySmall),
        headlineLarge: GoogleFonts.outfit(
          textStyle: baseTextTheme.headlineLarge,
        ),
        headlineMedium: GoogleFonts.outfit(
          textStyle: baseTextTheme.headlineMedium,
        ),
        headlineSmall: GoogleFonts.outfit(
          textStyle: baseTextTheme.headlineSmall,
        ),
        titleLarge: GoogleFonts.outfit(textStyle: baseTextTheme.titleLarge),
        titleMedium: GoogleFonts.outfit(textStyle: baseTextTheme.titleMedium),
      );
    }

    final primaryFamily = isArabic
        ? GoogleFonts.cairo().fontFamily
        : GoogleFonts.outfit().fontFamily;

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: bgWhite,
      primaryColor: navyMidnight,
      fontFamily: primaryFamily,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      colorScheme: const ColorScheme.light(
        primary: navyMidnight,
        secondary: goldPrimary,
        tertiary: goldLight,
        surface: bgWhite,
        error: errorRose,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: textPrimary,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Direct font style resolver matching modern attractive app standards:
  /// - Arabic: Cairo
  /// - English Headings / Numbers: Outfit
  /// - English Body / Subtitles: Plus Jakarta Sans
  static TextStyle font({
    bool isArabic = false,
    bool isHeading = false,
    bool isNumber = false,
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
  }) {
    if (isArabic) {
      return GoogleFonts.cairo(
        textStyle: textStyle,
        color: color,
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
        height: height,
      );
    }
    if (isHeading || isNumber) {
      return GoogleFonts.outfit(
        textStyle: textStyle,
        color: color,
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
        height: height,
      );
    }
    return GoogleFonts.plusJakartaSans(
      textStyle: textStyle,
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: height,
    );
  }
}
// new

const LinearGradient appBackgroundGradient = LinearGradient(
  begin: Alignment(1.2136, -0.4911),
  end: Alignment(-1.5708, 0.6356),
  colors: [
    Color(0xFFBBDAFE),
    Color(0xFFDDE7FB),
    Color(0xFFE1EAFC),
    Color(0xFFFFFFFF),
    Color(0xFFE9F0FD),
    Color(0xFFDCE7FB),
    Color(0xFFFAFCFE),
    Color(0xFFC1DBF9),
    Color(0xFFCEDFF9),
  ],
  stops: [0.0, 0.0663, 0.1794, 0.2436, 0.3504, 0.6128, 0.6916, 0.9816, 1.0],
);
