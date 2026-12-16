import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// Colours taken from the Stitch export (tailwind.config in each screen).
const ColorScheme _lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF3511DF),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFF4F3DF5),
  onPrimaryContainer: Color(0xFFDAD6FF),
  secondary: Color(0xFF00687B),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFF50DCFF),
  onSecondaryContainer: Color(0xFF005F71),
  tertiary: Color(0xFF674000),
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFF875500),
  onTertiaryContainer: Color(0xFFFFD4A2),
  error: Color(0xFFBF0715),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFFDAD6),
  onErrorContainer: Color(0xFF93000B),
  surface: Color(0xFFF4F2FA),
  onSurface: Color(0xFF16151F),
  onSurfaceVariant: Color(0xFF464556),
  outline: Color(0xFF777588),
  outlineVariant: Color(0xFFE2DEEE),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFFAF9FE),
  surfaceContainer: Color(0xFFEFECF8),
  surfaceContainerHigh: Color(0xFFE8E4F4),
  surfaceContainerHighest: Color(0xFFE0DCEE),
  inverseSurface: Color(0xFF302F3A),
  onInverseSurface: Color(0xFFF3EFFD),
  inversePrimary: Color(0xFFC4C0FF),
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
  surfaceTint: Color(0xFF3511DF),
);

const ColorScheme _darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFC4C0FF),
  onPrimary: Color(0xFF2100A4),
  primaryContainer: Color(0xFF4F3DF5),
  onPrimaryContainer: Color(0xFFDAD6FF),
  secondary: Color(0xFF48D7F9),
  onSecondary: Color(0xFF003641),
  secondaryContainer: Color(0xFF01B8D9),
  onSecondaryContainer: Color(0xFF004451),
  tertiary: Color(0xFFFFB95F),
  onTertiary: Color(0xFF472A00),
  tertiaryContainer: Color(0xFF875500),
  onTertiaryContainer: Color(0xFFFFD4A2),
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF690005),
  errorContainer: Color(0xFF93000B),
  onErrorContainer: Color(0xFFFFDAD6),
  surface: Color(0xFF0E0D16),
  onSurface: Color(0xFFECE9F6),
  onSurfaceVariant: Color(0xFFC7C4D9),
  outline: Color(0xFF918EA2),
  outlineVariant: Color(0xFF2E2C3D),
  surfaceContainerLowest: Color(0xFF181723),
  surfaceContainerLow: Color(0xFF1B1A25),
  surfaceContainer: Color(0xFF1F1F29),
  surfaceContainerHigh: Color(0xFF2A2933),
  surfaceContainerHighest: Color(0xFF35343F),
  inverseSurface: Color(0xFFE4E0EF),
  onInverseSurface: Color(0xFF302F3A),
  inversePrimary: Color(0xFF4E3BF4),
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
  surfaceTint: Color(0xFFC4C0FF),
);

/// Payment status colours (paid, pending, overdue, upcoming) for each theme.
class StatusColors {
  const StatusColors({
    required this.paid,
    required this.paidContainer,
    required this.pending,
    required this.pendingContainer,
    required this.overdue,
    required this.overdueContainer,
    required this.upcoming,
    required this.upcomingContainer,
  });

  final Color paid;
  final Color paidContainer;
  final Color pending;
  final Color pendingContainer;
  final Color overdue;
  final Color overdueContainer;
  final Color upcoming;
  final Color upcomingContainer;

  static const StatusColors light = StatusColors(
    paid: Color(0xFF006E2D),
    paidContainer: Color(0xFF7FFC97),
    pending: Color(0xFF904D00),
    pendingContainer: Color(0xFFFFDCC3),
    overdue: Color(0xFFBF0715),
    overdueContainer: Color(0xFFFFDAD6),
    upcoming: Color(0xFF64748B),
    upcomingContainer: Color(0xFFE2E8F0),
  );

  static const StatusColors dark = StatusColors(
    paid: Color(0xFF62DF7D),
    paidContainer: Color(0xFF005320),
    pending: Color(0xFFFFB77D),
    pendingContainer: Color(0xFF6E3900),
    overdue: Color(0xFFFFB4AB),
    overdueContainer: Color(0xFF93000B),
    upcoming: Color(0xFF918EA2),
    upcomingContainer: Color(0xFF35343F),
  );

  static StatusColors of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }
}

ThemeData buildKametiTheme(Brightness brightness) {
  final scheme = brightness == Brightness.dark ? _darkScheme : _lightScheme;
  // Start from the text theme of this brightness and colour it from the
  // scheme; the google_fonts default is the light (black) text theme, which
  // made text invisible on dark backgrounds.
  final base = GoogleFonts.plusJakartaSansTextTheme(
    ThemeData(brightness: brightness, useMaterial3: true).textTheme,
  ).apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

  final text = base.copyWith(
    displaySmall: GoogleFonts.spaceGrotesk(
      fontSize: 32,
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
    ),
    headlineMedium: GoogleFonts.spaceGrotesk(
      fontSize: 26,
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
    ),
    titleLarge: GoogleFonts.spaceGrotesk(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
    ),
    titleMedium: GoogleFonts.plusJakartaSans(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: scheme.onSurface,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 70,
      elevation: 0,
      backgroundColor: scheme.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primary.withValues(alpha: 0.12),
      indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 24,
          color: s.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant,
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4, vertical: 12)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        side: WidgetStatePropertyAll(BorderSide(color: scheme.outlineVariant)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? scheme.primary : scheme.surfaceContainerLowest,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? scheme.onPrimary : scheme.onSurface,
        ),
        textStyle: WidgetStatePropertyAll(
          GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLowest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
  );
}

/// Brand gradient used on the logo, hero cards and the draw wheel.
const LinearGradient kBrandGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF240BB8), Color(0xFF5B3BF6), Color(0xFF7A5CFF)],
);

const Color kGold = Color(0xFFFFBE5C);
const Color kOnline = Color(0xFF22C55E);
