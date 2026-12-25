import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The website's colours (src/app/globals.css), light and dark.
@immutable
class HandyColors extends ThemeExtension<HandyColors> {
  const HandyColors({
    required this.background, required this.foreground, required this.card, required this.primary, required this.onPrimary,
    required this.muted, required this.mutedForeground, required this.accent, required this.onAccent, required this.destructive,
    required this.border, required this.input, required this.brandSoft, required this.urgent, required this.onUrgent,
    required this.urgentSoft, required this.navy, required this.success, required this.successSoft, required this.sand,
    required this.sandStrong, required this.leaf, required this.clay, required this.skin, required this.sky, required this.onSky,
    required this.brand, required this.brandLine, required this.highlight, required this.star,
  });

  final Color background, foreground, card, primary, onPrimary, muted, mutedForeground, accent, onAccent, destructive, border, input;
  final Color brandSoft, urgent, onUrgent, urgentSoft, navy, success, successSoft, sand, sandStrong, leaf, clay, skin, sky, onSky;

  /// The full-colour tops of the main screens, the faint lines drawn on them, and the second colour of their headlines.
  final Color brand, brandLine, highlight;
  final Color star;

  static const light = HandyColors(
    background: Color(0xFFFCFEFF), foreground: Color(0xFF162137), card: Color(0xFFFFFFFF), primary: Color(0xFF00786C), onPrimary: Color(0xFFF9FDFC),
    muted: Color(0xFFF1F5F8), mutedForeground: Color(0xFF596475), accent: Color(0xFFE7F8F5), onAccent: Color(0xFF00363A), destructive: Color(0xFFB3000B),
    border: Color(0xFFE1E6EA), input: Color(0xFFD9DFE5), brandSoft: Color(0xFFE2F9F5), urgent: Color(0xFFC23F00), onUrgent: Color(0xFFFEFBF8),
    urgentSoft: Color(0xFFFFF2E5), navy: Color(0xFF121F37), success: Color(0xFF00713E), successSoft: Color(0xFFE3F6EA), sand: Color(0xFFFBEDD5),
    sandStrong: Color(0xFFE6C08D), leaf: Color(0xFF318F5A), clay: Color(0xFFC85B32), skin: Color(0xFFBF8B68), sky: Color(0xFFDDF3FA), onSky: Color(0xFF17455C),
    brand: Color(0xFF00786C), brandLine: Color(0xFF1C8A7E), highlight: Color(0xFFF8C384), star: Color(0xFFD98A1F),
  );

  static const dark = HandyColors(
    background: Color(0xFF0C1421), foreground: Color(0xFFF2F6F9), card: Color(0xFF141D2D), primary: Color(0xFF3EBBAC), onPrimary: Color(0xFF001A22),
    muted: Color(0xFF1F293A), mutedForeground: Color(0xFF9DA5B1), accent: Color(0xFF13323C), onAccent: Color(0xFFF2F6F9), destructive: Color(0xFFFF6467),
    border: Color(0x1AFFFFFF), input: Color(0x26FFFFFF), brandSoft: Color(0xFF023538), urgent: Color(0xFFEB7C33), onUrgent: Color(0xFF250F07),
    urgentSoft: Color(0xFF45240F), navy: Color(0xFF050B18), success: Color(0xFF47B777), successSoft: Color(0xFF12301F), sand: Color(0xFF362C1C),
    sandStrong: Color(0xFF8D6B39), leaf: Color(0xFF49A46E), clay: Color(0xFFD56E49), skin: Color(0xFFC6916E), sky: Color(0xFF172C33), onSky: Color(0xFFBFE3EF),
    brand: Color(0xFF044B47), brandLine: Color(0xFF115C57), highlight: Color(0xFFF8C384), star: Color(0xFFF8C384),
  );

  @override
  HandyColors copyWith() => this;
  @override
  HandyColors lerp(HandyColors? other, double t) => other == null || t < 0.5 ? this : other;
}

const _font = 'packages/handy_core/Sora';
const _otherLetters = ['packages/handy_core/NotoSerifSinhala', 'packages/handy_core/NotoSansTamil'];

/// Corner sizes, from the app design: round and soft, with one large corner where the page meets the coloured top.
abstract final class Corners {
  static const small = 10.0, medium = 16.0, large = 22.0, sheet = 48.0;
}

ThemeData handyTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? HandyColors.light : HandyColors.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.primary, onPrimary: c.onPrimary, primaryContainer: c.accent, onPrimaryContainer: c.onAccent,
    secondary: c.muted, onSecondary: c.foreground, secondaryContainer: c.accent, onSecondaryContainer: c.onAccent,
    error: c.destructive, onError: brightness == Brightness.light ? Colors.white : c.onPrimary,
    surface: c.background, onSurface: c.foreground, onSurfaceVariant: c.mutedForeground,
    surfaceContainerLowest: c.card, surfaceContainerLow: c.card, surfaceContainer: c.card, surfaceContainerHigh: c.card, surfaceContainerHighest: c.muted,
    outline: c.input, outlineVariant: c.border, surfaceTint: Colors.transparent, inverseSurface: c.foreground, onInverseSurface: c.background,
  );
  TextStyle style(double size, FontWeight weight, {double height = 1.4, Color? color}) =>
      TextStyle(fontFamily: _font, fontFamilyFallback: _otherLetters, fontSize: size, fontWeight: weight, height: height, color: color ?? c.foreground, letterSpacing: 0);
  OutlineInputBorder field(Color color, [double width = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(Corners.medium), borderSide: BorderSide(color: color, width: width));
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,
    fontFamily: _font,
    fontFamilyFallback: _otherLetters,
    extensions: [c],
    splashFactory: InkSparkle.splashFactory,
    textTheme: TextTheme(
      displaySmall: style(32, FontWeight.w700, height: 1.2),
      headlineMedium: style(26, FontWeight.w700, height: 1.25),
      headlineSmall: style(21, FontWeight.w700, height: 1.3),
      titleLarge: style(18, FontWeight.w700, height: 1.35),
      titleMedium: style(15, FontWeight.w600),
      titleSmall: style(13.5, FontWeight.w600),
      bodyLarge: style(15, FontWeight.w400, height: 1.5),
      bodyMedium: style(14, FontWeight.w400, height: 1.5),
      bodySmall: style(12.5, FontWeight.w400, height: 1.45, color: c.mutedForeground),
      labelLarge: style(15, FontWeight.w600),
      labelMedium: style(12.5, FontWeight.w600),
      labelSmall: style(11, FontWeight.w600),
    ),
    dividerTheme: DividerThemeData(color: c.border, space: 1, thickness: 1),
    iconTheme: IconThemeData(color: c.foreground, size: 22),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: c.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      hintStyle: style(14.5, FontWeight.w400, color: c.mutedForeground),
      errorStyle: style(12.5, FontWeight.w500, color: c.destructive),
      errorMaxLines: 4,
      counterStyle: style(12, FontWeight.w400, color: c.mutedForeground),
      border: field(c.input),
      enabledBorder: field(c.input),
      disabledBorder: field(c.border),
      focusedBorder: field(c.primary, 1.6),
      errorBorder: field(c.destructive),
      focusedErrorBorder: field(c.destructive, 1.6),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: brightness == Brightness.light ? c.navy : const Color(0xFF2A3548),
      contentTextStyle: style(14, FontWeight.w500, color: Colors.white),
      actionTextColor: c.highlight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Corners.medium)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.background,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      showDragHandle: true,
      dragHandleColor: c.input,
    ),
    dialogTheme: DialogThemeData(backgroundColor: c.background, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Corners.large))),
    datePickerTheme: DatePickerThemeData(backgroundColor: c.background, surfaceTintColor: Colors.transparent),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.primary, linearTrackColor: c.muted),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: PredictiveBackPageTransitionsBuilder(), TargetPlatform.iOS: CupertinoPageTransitionsBuilder()}),
  );
}

extension HandyLook on BuildContext {
  HandyColors get c => Theme.of(this).extension<HandyColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

/// Clock and battery in white over the coloured tops, or in the page's own colour.
SystemUiOverlayStyle statusBar({required bool onColour, required bool dark}) => (onColour || dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: dark ? HandyColors.dark.card : HandyColors.light.card,
      systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    );
