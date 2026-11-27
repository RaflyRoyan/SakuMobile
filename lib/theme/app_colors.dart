import 'package:flutter/material.dart';

/// One full set of colour tokens. [SakuPalette.light] and [SakuPalette.dark]
/// are the "Midnight" design (blue accent); see the design canvas.
@immutable
class SakuPalette {
  const SakuPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.ink,
    required this.inkSoft,
    required this.muted,
    required this.border,
    required this.borderStrong,
    required this.divider,
    required this.track,
    required this.dashed,
    required this.hover,
    required this.primary,
    required this.onPrimary,
    required this.primaryDark,
    required this.accent,
    required this.deep,
    required this.mint,
    required this.mintText,
    required this.mintBright,
    required this.peachBright,
    required this.masuk,
    required this.out,
    required this.outBg,
    required this.outText,
    required this.inBg,
    required this.transfer,
    required this.transferBg,
    required this.infoText,
    required this.warn,
    required this.warnBg,
    required this.warnText,
    required this.warnStrong,
    required this.chart,
    required this.chartRest,
    required this.scrim,
    required this.navBar,
    required this.danger,
    required this.violet,
    required this.violetBg,
    required this.teal,
    required this.tealBg,
    required this.glow,
  });

  final Brightness brightness;

  // Base
  final Color background;
  final Color surface;

  /// Sheets, dialogs and the floating nav: one step above [surface].
  final Color surfaceRaised;
  final Color ink;
  final Color inkSoft;
  final Color muted;
  final Color border;
  final Color borderStrong;
  final Color divider;
  final Color track;
  final Color dashed;
  final Color hover;

  // Brand
  /// Fill for primary buttons, active nav, selected chips (text [onPrimary]).
  final Color primary;
  final Color onPrimary;
  final Color primaryDark;

  /// Blue for text and icons on [background]/[surface] (links, active labels).
  final Color accent;

  /// Hero card background. Text on it: [mintText] (soft), white (strong),
  /// [mintBright] (positive), [peachBright] (negative), [mint] (accent).
  final Color deep;
  final Color mint;
  final Color mintText;
  final Color mintBright;
  final Color peachBright;

  // Semantic: in / out / transfer
  final Color masuk;
  final Color out;
  final Color outBg;
  final Color outText;
  final Color inBg;
  final Color transfer;
  final Color transferBg;
  final Color infoText;

  // Warning
  final Color warn;
  final Color warnBg;
  final Color warnText;
  final Color warnStrong;

  // Chart series, ordered by visual weight
  final List<Color> chart;
  final Color chartRest;

  // Overlay
  final Color scrim;
  final Color navBar;

  /// Strong red fill for destructive buttons, swipe-to-delete and error toasts (white text).
  final Color danger;

  // Extra tints for avatars/badges
  final Color violet;
  final Color violetBg;
  final Color teal;
  final Color tealBg;

  /// Soft blurred blob behind hero areas.
  final Color glow;

  bool get isDark => brightness == Brightness.dark;

  static const light = SakuPalette(
    brightness: Brightness.light,
    background: Color(0xFFF4F6FB),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFFFFFFF),
    ink: Color(0xFF0B1220),
    inkSoft: Color(0xFF364152),
    muted: Color(0xFF5B6478),
    border: Color(0xFFE3E7F0),
    borderStrong: Color(0xFFCBD2DF),
    divider: Color(0xFFEDF0F6),
    track: Color(0xFFE6EAF2),
    dashed: Color(0xFFA3ADBF),
    hover: Color(0xFFF8F9FC),
    primary: Color(0xFF2563EB),
    onPrimary: Color(0xFFFFFFFF),
    primaryDark: Color(0xFF1D4ED8),
    accent: Color(0xFF2563EB),
    deep: Color(0xFF1B3FA8),
    mint: Color(0xFFDCE6FF),
    mintText: Color(0xFFC9D6FF),
    mintBright: Color(0xFF6EE7B7),
    peachBright: Color(0xFFFCA5A5),
    masuk: Color(0xFF047857),
    out: Color(0xFFDC2626),
    outBg: Color(0xFFFDECEC),
    outText: Color(0xFF991B1B),
    inBg: Color(0xFFE3F6EE),
    transfer: Color(0xFF3B5BDB),
    transferBg: Color(0xFFE6ECFF),
    infoText: Color(0xFF1E3A8A),
    warn: Color(0xFFB7791F),
    warnBg: Color(0xFFFFF4D6),
    warnText: Color(0xFF5E3F00),
    warnStrong: Color(0xFF8A5A00),
    chart: [
      Color(0xFF2563EB),
      Color(0xFFEF4444),
      Color(0xFF10B981),
      Color(0xFFF59E0B),
      Color(0xFF8B5CF6),
      Color(0xFF06B6D4),
      Color(0xFFEC4899),
    ],
    chartRest: Color(0xFFA3ADBF),
    scrim: Color(0x730B1220),
    navBar: Color(0xF2FFFFFF),
    danger: Color(0xFFB91C1C),
    violet: Color(0xFF6D28D9),
    violetBg: Color(0xFFEFE9FB),
    teal: Color(0xFF0F766E),
    tealBg: Color(0xFFDDF3F0),
    glow: Color(0x1F2563EB),
  );

  static const dark = SakuPalette(
    brightness: Brightness.dark,
    background: Color(0xFF070B14),
    surface: Color(0xFF111726),
    surfaceRaised: Color(0xFF161D2E),
    ink: Color(0xFFE8ECF4),
    inkSoft: Color(0xFFC5CCDA),
    muted: Color(0xFF8E98AD),
    border: Color(0xFF1E2535),
    borderStrong: Color(0xFF2B3346),
    divider: Color(0xFF19202E),
    track: Color(0xFF222A3B),
    dashed: Color(0xFF3E485C),
    hover: Color(0xFF161D2C),
    primary: Color(0xFF2F6BFF),
    onPrimary: Color(0xFFFFFFFF),
    primaryDark: Color(0xFF9DB8FF),
    accent: Color(0xFF7FA3FF),
    deep: Color(0xFF1B3FA8),
    mint: Color(0xFF9DB8FF),
    mintText: Color(0xFFB8C8F5),
    mintBright: Color(0xFF6EE7B7),
    peachBright: Color(0xFFFCA5A5),
    masuk: Color(0xFF6EE7B7),
    out: Color(0xFFFCA5A5),
    outBg: Color(0xFF2A1519),
    outText: Color(0xFFFECACA),
    inBg: Color(0xFF0F2620),
    transfer: Color(0xFF9DB8FF),
    transferBg: Color(0xFF141F3D),
    infoText: Color(0xFFC7D5FF),
    warn: Color(0xFFFCD34D),
    warnBg: Color(0xFF2A2310),
    warnText: Color(0xFFFDE68A),
    warnStrong: Color(0xFFFCD34D),
    chart: [
      Color(0xFF2F6BFF),
      Color(0xFFFCA5A5),
      Color(0xFF6EE7B7),
      Color(0xFFFCD34D),
      Color(0xFFC4B5FD),
      Color(0xFF67E8F9),
      Color(0xFFF9A8D4),
    ],
    chartRest: Color(0xFF5B6478),
    scrim: Color(0xB3000000),
    navBar: Color(0xE0141A28),
    danger: Color(0xFFB91C1C),
    violet: Color(0xFFC4B5FD),
    violetBg: Color(0xFF221B3A),
    teal: Color(0xFF5EEAD4),
    tealBg: Color(0xFF0E2A2A),
    glow: Color(0x472F6BFF),
  );
}

/// Active colour tokens. The values follow the current [SakuPalette], set by
/// `SakuApp` from the theme setting (Sistem / Terang / Gelap) via [use]; the
/// app then rebuilds the whole tree, so read these in `build`, never cache
/// them in `static final`/`const`.
abstract final class AppColors {
  static SakuPalette _p = SakuPalette.light;

  static SakuPalette get palette => _p;
  static bool get isDark => _p.isDark;
  static void use(SakuPalette p) => _p = p;

  static Color get background => _p.background;
  static Color get surface => _p.surface;
  static Color get surfaceRaised => _p.surfaceRaised;
  static Color get ink => _p.ink;
  static Color get inkSoft => _p.inkSoft;
  static Color get muted => _p.muted;
  static Color get border => _p.border;
  static Color get borderStrong => _p.borderStrong;
  static Color get divider => _p.divider;
  static Color get track => _p.track;
  static Color get dashed => _p.dashed;
  static Color get hover => _p.hover;

  static Color get primary => _p.primary;
  static Color get onPrimary => _p.onPrimary;
  static Color get primaryDark => _p.primaryDark;
  static Color get accent => _p.accent;
  static Color get deep => _p.deep;
  static Color get mint => _p.mint;
  static Color get mintText => _p.mintText;
  static Color get mintBright => _p.mintBright;
  static Color get peachBright => _p.peachBright;

  static Color get masuk => _p.masuk;
  static Color get out => _p.out;
  static Color get outBg => _p.outBg;
  static Color get outText => _p.outText;
  static Color get inBg => _p.inBg;
  static Color get transfer => _p.transfer;
  static Color get transferBg => _p.transferBg;
  static Color get infoText => _p.infoText;

  static Color get warn => _p.warn;
  static Color get warnBg => _p.warnBg;
  static Color get warnText => _p.warnText;
  static Color get warnStrong => _p.warnStrong;

  static List<Color> get chart => _p.chart;
  static Color get chartRest => _p.chartRest;

  static Color get scrim => _p.scrim;
  static Color get navBar => _p.navBar;
  static Color get danger => _p.danger;
  static Color get violet => _p.violet;
  static Color get violetBg => _p.violetBg;
  static Color get teal => _p.teal;
  static Color get tealBg => _p.tealBg;
  static Color get glow => _p.glow;
}
