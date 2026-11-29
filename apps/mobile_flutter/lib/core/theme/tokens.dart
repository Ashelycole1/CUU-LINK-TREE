import 'package:flutter/material.dart';

/// Colours for the app's own screens (Discover, Saved, Host, Profile), in
/// a dark and a light version.
///
/// Mirrors `apps/web/src/styles/tokens.css`, dark and light, so the app
/// and the website look the same in either mode. A host's public page
/// never uses these: it uses the host's own appearance (`page_theme.dart`).
///
/// Widgets read the current one with `context.colors`, so a switch
/// between light and dark repaints everything at once.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  /// Creates a palette. The app only uses [dark] and [light].
  const new({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.border,
    required this.borderStrong,
    required this.text,
    required this.textMuted,
    required this.textSubtle,
    required this.accent,
    required this.accentInk,
    required this.onAccent,
    required this.success,
    required this.danger,
  });

  /// The Spotify-style dark palette.
  static const AppPalette dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF121212),
    surface: Color(0xFF181818),
    surfaceRaised: Color(0xFF282828),
    border: Color(0xFF2A2A2A),
    borderStrong: Color(0xFF3D3D3D),
    text: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB3B3B3),
    textSubtle: Color(0xFF8A8A8A),
    accent: Color(0xFFFFC72C),
    accentInk: Color(0xFFFFC72C),
    onAccent: Color(0xFF121212),
    success: Color(0xFF3DDC84),
    danger: Color(0xFFF15E6C),
  );

  /// The light palette, the website's `[data-theme="light"]`.
  static const AppPalette light = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFFBFBFA),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFF0F0EE),
    border: Color(0xFFE6E6E3),
    borderStrong: Color(0xFFCBCBC7),
    text: Color(0xFF121212),
    textMuted: Color(0xFF4F4F4C),
    textSubtle: Color(0xFF6B6B67),
    accent: Color(0xFFFFC72C),
    accentInk: Color(0xFF8A6100),
    onAccent: Color(0xFF121212),
    success: Color(0xFF1B8A4F),
    danger: Color(0xFFC4243F),
  );

  /// Whether this is the dark or the light palette.
  final Brightness brightness;

  /// The page background.
  final Color background;

  /// Cards, sheets and the navigation bar.
  final Color surface;

  /// Raised elements on a surface: inputs, chips, icon wells, pressed rows.
  final Color surfaceRaised;

  /// Hairlines between rows and around inputs.
  final Color border;

  /// Borders that must stay visible, such as a focused input.
  final Color borderStrong;

  /// Primary text and active icons.
  final Color text;

  /// Secondary text (9.9:1 on dark, 8.1:1 on light).
  final Color textMuted;

  /// Tertiary text, still AA for small sizes on both backgrounds.
  final Color textSubtle;

  /// The one accent (Event Tree sunflower), as a fill: primary actions,
  /// the selected state and the live dot.
  final Color accent;

  /// The accent used as text or a thin line. Sunflower is too pale to
  /// read on the light background, so light mode uses a darker shade.
  final Color accentInk;

  /// Text and icons placed on [accent].
  final Color onAccent;

  /// Confirmations.
  final Color success;

  /// Errors and destructive actions.
  final Color danger;

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? b;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceRaised: mix(surfaceRaised, other.surfaceRaised),
      border: mix(border, other.border),
      borderStrong: mix(borderStrong, other.borderStrong),
      text: mix(text, other.text),
      textMuted: mix(textMuted, other.textMuted),
      textSubtle: mix(textSubtle, other.textSubtle),
      accent: mix(accent, other.accent),
      accentInk: mix(accentInk, other.accentInk),
      onAccent: mix(onAccent, other.onAccent),
      success: mix(success, other.success),
      danger: mix(danger, other.danger),
    );
  }
}

/// `context.colors`: the palette of the theme in use.
extension AppColorsOf on BuildContext {
  /// The current palette, dark if the theme somehow has none.
  AppPalette get colors =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.dark;
}

/// Spacing on a 4 dp grid.
abstract final class AppSpacing {
  /// 4 dp.
  static const double xs = 4;

  /// 8 dp.
  static const double sm = 8;

  /// 12 dp.
  static const double md = 12;

  /// 16 dp: the screen gutter.
  static const double lg = 16;

  /// 24 dp: between sections.
  static const double xl = 24;

  /// 32 dp.
  static const double xxl = 32;

  /// 48 dp: the minimum touch target.
  static const double touch = 48;
}

/// Corner radii (cards stay between 8 and 12 dp, plan §4).
abstract final class AppRadii {
  /// 4 dp: badges.
  static const double xs = 4;

  /// 8 dp: tiles and inputs.
  static const double md = 8;

  /// 12 dp: cards and sheets.
  static const double lg = 12;

  /// Fully rounded: buttons and chips.
  static const double pill = 999;
}

/// The type scale. Figtree everywhere in the app chrome, as on the web.
abstract final class AppType {
  /// The bundled app font (see `pubspec.yaml`).
  static const String fontFamily = 'Figtree';

  /// Screen titles ("Discover").
  static const TextStyle display = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    height: 1.15,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
  );

  /// Section headings ("This week").
  static const TextStyle heading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );

  /// Card and row titles.
  static const TextStyle title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 1.3,
    fontWeight: FontWeight.w700,
  );

  /// Body copy.
  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    height: 1.45,
    fontWeight: FontWeight.w400,
  );

  /// Buttons, chips and tab labels.
  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    height: 1.2,
    fontWeight: FontWeight.w600,
  );

  /// Metadata: dates, counts, venues.
  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w500,
  );
}

/// Motion: short and ease-out, nothing bouncy (matches the web).
abstract final class AppMotion {
  /// Taps and toggles.
  static const Duration fast = Duration(milliseconds: 150);

  /// Page and sheet transitions.
  static const Duration normal = Duration(milliseconds: 200);

  /// The web's `cubic-bezier(0.22, 1, 0.36, 1)`.
  static const Curve easeOut = Cubic(0.22, 1, 0.36, 1);
}
