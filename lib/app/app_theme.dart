import 'package:material_ui/material_ui.dart';

import 'app_page_route.dart';

const Color kSeedColor = Color(0xFF3949AB);

ThemeData buildAppTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: kSeedColor,
    brightness: brightness,
  );
  final dark = brightness == Brightness.dark;
  final cardColor = dark
      ? scheme.surfaceContainerHigh
      : scheme.surfaceContainerLow;
  final borderColor = scheme.outlineVariant.withAlpha(dark ? 150 : 180);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: SlideFadePageTransitionsBuilder(),
        TargetPlatform.iOS: SlideFadePageTransitionsBuilder(),
        TargetPlatform.macOS: SlideFadePageTransitionsBuilder(),
        TargetPlatform.windows: SlideFadePageTransitionsBuilder(),
        TargetPlatform.linux: SlideFadePageTransitionsBuilder(),
      },
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: cardColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor, width: 1),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark
          ? scheme.surfaceContainerHigh
          : scheme.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 1.8),
      ),
    ),
    dialogTheme: DialogThemeData(
      elevation: 6,
      backgroundColor: dark
          ? scheme.surfaceContainerHigh
          : scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark
          ? scheme.surfaceContainerHigh
          : scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark
          ? scheme.surfaceContainer
          : scheme.surfaceContainerLow,
      indicatorColor: scheme.secondaryContainer,
    ),
    dividerTheme: DividerThemeData(color: borderColor, thickness: 1),
  );
}

/// Border for catalog section cards: a visible keyring-coloured rim when the
/// keyring has a colour, otherwise the theme outline.
Color catalogSectionBorderColor(BuildContext context, int? colorValue) {
  final scheme = Theme.of(context).colorScheme;
  final dark = Theme.of(context).brightness == Brightness.dark;
  if (colorValue == null)
    return scheme.outlineVariant.withAlpha(dark ? 190 : 200);
  final base = Color(colorValue);
  return dark ? base.withAlpha(190) : base.withAlpha(170);
}

/// Soft background tint for catalog section headers.
Color catalogSectionHeaderTint(BuildContext context, int? colorValue) {
  final scheme = Theme.of(context).colorScheme;
  final dark = Theme.of(context).brightness == Brightness.dark;
  final base = dark ? scheme.surfaceContainerHigh : scheme.surfaceContainer;
  if (colorValue == null) return base;
  return Color.alphaBlend(Color(colorValue).withAlpha(dark ? 36 : 24), base);
}
