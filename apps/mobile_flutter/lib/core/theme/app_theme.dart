import 'package:event_tree/core/theme/tokens.dart';
import 'package:flutter/material.dart';

/// The app's own theme, dark (Spotify-style, plan §4) or light.
///
/// The colour scheme is written by hand from an [AppPalette] rather than
/// generated from a seed, so every surface matches the web exactly. A
/// host's page is styled from their own appearance, in either mode.
abstract final class AppTheme {
  /// The dark theme.
  static ThemeData dark() => from(AppPalette.dark);

  /// The light theme.
  static ThemeData light() => from(AppPalette.light);

  /// The theme for [p].
  static ThemeData from(AppPalette p) {
    final scheme = ColorScheme(
      brightness: p.brightness,
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.text,
      onSecondary: p.background,
      error: p.danger,
      onError: p.background,
      surface: p.background,
      onSurface: p.text,
      onSurfaceVariant: p.textMuted,
      surfaceContainerLowest: p.background,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surfaceRaised,
      surfaceContainerHighest: p.surfaceRaised,
      outline: p.borderStrong,
      outlineVariant: p.border,
    );

    const textTheme = TextTheme(
      displaySmall: AppType.display,
      headlineSmall: AppType.heading,
      titleMedium: AppType.title,
      bodyLarge: AppType.body,
      bodyMedium: AppType.body,
      labelLarge: AppType.label,
      labelMedium: AppType.label,
      bodySmall: AppType.caption,
      labelSmall: AppType.caption,
    );

    final pill = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.pill),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      colorScheme: scheme,
      extensions: [p],
      fontFamily: AppType.fontFamily,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      textTheme: textTheme.apply(bodyColor: p.text, displayColor: p.text),
      iconTheme: IconThemeData(color: p.text, size: 24),
      dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppType.title,
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
      ),
      // Spotify-style tabs: no pill indicator, white when selected,
      // muted otherwise. The accent is kept for actions.
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        elevation: 0,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? p.text
                : p.textSubtle,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => AppType.caption.copyWith(
            color: states.contains(WidgetState.selected)
                ? p.text
                : p.textSubtle,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.onAccent,
          minimumSize: const Size(AppSpacing.touch, AppSpacing.touch),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          textStyle: AppType.label.copyWith(fontWeight: FontWeight.w700),
          shape: pill,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          minimumSize: const Size(AppSpacing.touch, AppSpacing.touch),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          side: BorderSide(color: p.textSubtle),
          textStyle: AppType.label.copyWith(fontWeight: FontWeight.w700),
          shape: pill,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.text,
          minimumSize: const Size(AppSpacing.touch, AppSpacing.touch),
          textStyle: AppType.label,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surfaceRaised,
        selectedColor: p.text,
        labelStyle: AppType.label.copyWith(color: p.text),
        secondaryLabelStyle: AppType.label.copyWith(color: p.background),
        side: BorderSide.none,
        shape: pill,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surfaceRaised,
        hintStyle: AppType.body.copyWith(color: p.textSubtle),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide(color: p.text),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.text,
        contentTextStyle: AppType.body.copyWith(color: p.background),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.text),
    );
  }
}
