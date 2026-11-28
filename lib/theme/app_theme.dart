import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  /// Body font family (Inter), registered on first [build].
  static String? body;

  /// Display font family (Space Grotesk) for amounts and headings.
  static String? display;

  static void _registerFonts() {
    if (display != null) return;
    // google_fonts' TextTheme helpers return material_ui's TextTheme, which
    // doesn't match flutter/material's, so register the families by name and
    // request each weight the design uses so the files get loaded.
    for (final w in const [FontWeight.w400, FontWeight.w500, FontWeight.w600, FontWeight.w700]) {
      body = GoogleFonts.inter(fontWeight: w).fontFamily;
    }
    for (final w in const [FontWeight.w500, FontWeight.w600, FontWeight.w700]) {
      display = GoogleFonts.spaceGrotesk(fontWeight: w).fontFamily;
    }
  }

  /// Theme for the active [AppColors.palette].
  static ThemeData build() {
    _registerFonts();
    final c = AppColors.palette;
    final scheme = ColorScheme.fromSeed(
      seedColor: c.primary,
      brightness: c.brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      surface: c.surface,
      onSurface: c.ink,
      error: c.out,
      outline: c.borderStrong,
      outlineVariant: c.border,
    ).copyWith(surfaceContainerHigh: c.surfaceRaised, surfaceContainerHighest: c.surfaceRaised, surfaceContainer: c.surfaceRaised);
    final base = ThemeData(
      useMaterial3: true,
      brightness: c.brightness,
      fontFamily: body,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
    );
    final text = base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: c.borderStrong),
    );
    const stadium = StadiumBorder();
    return base.copyWith(
      textTheme: text,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: BorderSide(color: c.primary, width: 1.5)),
        hintStyle: TextStyle(color: c.muted),
        labelStyle: TextStyle(color: c.muted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          shape: stadium,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.ink,
          side: BorderSide(color: c.borderStrong),
          shape: stadium,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: c.accent)),
      iconTheme: IconThemeData(color: c.ink),
      dividerColor: c.divider,
      dividerTheme: DividerThemeData(color: c.divider, space: 1, thickness: 1),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: c.surfaceRaised, modalBackgroundColor: c.surfaceRaised, surfaceTintColor: Colors.transparent),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: c.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: c.deep,
        headerForegroundColor: Colors.white,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.isDark ? c.surfaceRaised : c.ink,
        contentTextStyle: TextStyle(color: c.isDark ? c.ink : c.background, fontSize: 14),
        actionTextColor: c.isDark ? c.accent : c.mint,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : c.muted),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.primary : c.track),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      chipTheme: ChipThemeData(shape: StadiumBorder(side: BorderSide(color: c.borderStrong)), backgroundColor: c.surface, side: BorderSide(color: c.borderStrong)),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        elevation: 2,
        shape: const StadiumBorder(),
        extendedTextStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.primary),
      popupMenuTheme: PopupMenuThemeData(color: c.surfaceRaised, surfaceTintColor: Colors.transparent),
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.ink,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: overlay,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }

  /// Status/navigation bar icons that match the active palette.
  static SystemUiOverlayStyle get overlay => AppColors.isDark
      ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: AppColors.background)
      : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: AppColors.background);

  /// Display style (Space Grotesk) for amounts and titles.
  static TextStyle num({double fontSize = 16, FontWeight fontWeight = FontWeight.w600, Color? color, double? letterSpacing, double? height}) => TextStyle(
        fontFamily: display,
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing ?? (fontSize >= 28 ? -0.03 * fontSize : null),
        height: height,
        fontFeatures: tabular,
      );

  /// Tabular figures so amounts line up.
  static const tabular = [FontFeature.tabularFigures()];
}
