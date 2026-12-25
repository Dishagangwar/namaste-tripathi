import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'motion.dart';

/// One selectable colour theme. Every colour that gives the app its
/// character comes from here; status colours (success, danger, star) are the
/// same in every theme on purpose, so "green" always means good.
class AppPalette {
  const AppPalette({
    required this.id,
    required this.name,
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.tintSurface,
    required this.tintSoft,
    required this.scaffold,
    required this.border,
    required this.text,
    required this.muted,
    required this.faint,
    required this.gradientStart,
    required this.gradientEnd,
  });

  final String id;
  final String name;
  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final Color tintSurface;

  /// A paler cousin of [tintSurface], for quiet panels and icon tiles.
  final Color tintSoft;
  final Color scaffold;
  final Color border;
  final Color text;
  final Color muted;
  final Color faint;
  final Color gradientStart;
  final Color gradientEnd;

  /// The original look.
  static const amber = AppPalette(
    id: 'amber',
    name: 'Amber',
    primary: Color(0xFF8A5A00),
    primaryDark: Color(0xFF5E3D00),
    primaryLight: Color(0xFFA16207),
    tintSurface: Color(0xFFFDF3D1),
    tintSoft: Color(0xFFF8F2E0),
    scaffold: Color(0xFFFFFBEF),
    border: Color(0xFFEDE3C6),
    text: Color(0xFF1F1A0E),
    muted: Color(0xFF6F6652),
    faint: Color(0xFFA2987E),
    gradientStart: Color(0xFF7A4F00),
    gradientEnd: Color(0xFFA87C0A),
  );

  static const emerald = AppPalette(
    id: 'emerald',
    name: 'Emerald',
    primary: Color(0xFF047857),
    primaryDark: Color(0xFF065F46),
    primaryLight: Color(0xFF0B7D5B),
    tintSurface: Color(0xFFD1FAE5),
    tintSoft: Color(0xFFE8F7EF),
    scaffold: Color(0xFFF4FBF7),
    border: Color(0xFFCDE8DA),
    text: Color(0xFF0F1F18),
    muted: Color(0xFF4F6B5E),
    faint: Color(0xFF8DA89A),
    gradientStart: Color(0xFF065F46),
    gradientEnd: Color(0xFF0E9F6E),
  );

  static const ocean = AppPalette(
    id: 'ocean',
    name: 'Ocean',
    primary: Color(0xFF1D4ED8),
    primaryDark: Color(0xFF1E3A8A),
    primaryLight: Color(0xFF2563EB),
    tintSurface: Color(0xFFDBEAFE),
    tintSoft: Color(0xFFEDF3FD),
    scaffold: Color(0xFFF5F9FF),
    border: Color(0xFFD3E0F5),
    text: Color(0xFF0F172A),
    muted: Color(0xFF51607A),
    faint: Color(0xFF94A3BD),
    gradientStart: Color(0xFF1E40AF),
    gradientEnd: Color(0xFF3B82F6),
  );

  static const rose = AppPalette(
    id: 'rose',
    name: 'Rose',
    primary: Color(0xFFBE123C),
    primaryDark: Color(0xFF881337),
    primaryLight: Color(0xFFD01A45),
    tintSurface: Color(0xFFFFE4E6),
    tintSoft: Color(0xFFFCEFF0),
    scaffold: Color(0xFFFFF7F8),
    border: Color(0xFFF5D5DA),
    text: Color(0xFF2A0F15),
    muted: Color(0xFF7A5560),
    faint: Color(0xFFB79AA2),
    gradientStart: Color(0xFF9F1239),
    gradientEnd: Color(0xFFF43F5E),
  );

  static const violet = AppPalette(
    id: 'violet',
    name: 'Violet',
    primary: Color(0xFF6D28D9),
    primaryDark: Color(0xFF4C1D95),
    primaryLight: Color(0xFF7C3AED),
    tintSurface: Color(0xFFEDE9FE),
    tintSoft: Color(0xFFF5F2FE),
    scaffold: Color(0xFFFAF8FF),
    border: Color(0xFFE2DAF5),
    text: Color(0xFF1E1535),
    muted: Color(0xFF5E5578),
    faint: Color(0xFF9E97B5),
    gradientStart: Color(0xFF5B21B6),
    gradientEnd: Color(0xFF8B5CF6),
  );

  static const slate = AppPalette(
    id: 'slate',
    name: 'Slate',
    primary: Color(0xFF334155),
    primaryDark: Color(0xFF1E293B),
    primaryLight: Color(0xFF475569),
    tintSurface: Color(0xFFE2E8F0),
    tintSoft: Color(0xFFF1F5F9),
    scaffold: Color(0xFFF8FAFC),
    border: Color(0xFFDDE3EC),
    text: Color(0xFF0F172A),
    muted: Color(0xFF556070),
    faint: Color(0xFF94A3B8),
    gradientStart: Color(0xFF1E293B),
    gradientEnd: Color(0xFF475569),
  );

  static const all = [amber, emerald, ocean, rose, violet, slate];

  /// The palette in use. Set by the app when the user picks one; read
  /// through [AppColors].
  static AppPalette current = amber;

  static AppPalette byId(String id) =>
      all.firstWhere((p) => p.id == id, orElse: () => amber);
}

/// Design tokens: pale surfaces over white cards, with a deep accent for
/// anything interactive. The accent comes from the selected [AppPalette].
///
/// Pale tints can only ever be surfaces. As a button fill they leave white
/// label text at roughly 1.2:1, which is illegible, so each palette's
/// primary colours are dark enough that white sits on them safely (at least
/// 4.5:1 for body text).
///
/// These are getters, not constants, so they cannot be used in a `const`
/// expression: the value changes when the user changes theme.
class AppColors {
  static Color get primary => AppPalette.current.primary;
  static Color get primaryDark => AppPalette.current.primaryDark;
  static Color get primaryLight => AppPalette.current.primaryLight;
  static Color get tintSurface => AppPalette.current.tintSurface;
  static Color get tintSoft => AppPalette.current.tintSoft;
  static Color get gradientStart => AppPalette.current.gradientStart;
  static Color get gradientEnd => AppPalette.current.gradientEnd;

  static Color get scaffold => AppPalette.current.scaffold;
  static const surface = Colors.white;
  static Color get border => AppPalette.current.border;

  static Color get text => AppPalette.current.text;
  static Color get muted => AppPalette.current.muted;
  static Color get faint => AppPalette.current.faint;

  static const star = Color(0xFFF5A524);
  static const success = Color(0xFF16A34A);
  static const successBg = Color(0xFFD9F7E3);
  static const danger = Color(0xFFDC2626);
  static const veg = Color(0xFF16A34A);
  static const nonVeg = Color(0xFFDC2626);
}

class AppRadius {
  static const card = 18.0;
  static const chip = 30.0;
  static const button = 14.0;
  static const sheet = 26.0;
}

final List<BoxShadow> kSoftShadow = [
  BoxShadow(
    color: const Color(0xFF3A2A05).withValues(alpha: 0.07),
    blurRadius: 18,
    offset: const Offset(0, 6),
  ),
];

final List<BoxShadow> kLiftShadow = [
  BoxShadow(
    color: const Color(0xFF3A2A05).withValues(alpha: 0.14),
    blurRadius: 26,
    offset: const Offset(0, 10),
  ),
];

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      surface: AppColors.surface,
    ),
    scaffoldBackgroundColor: AppColors.scaffold,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        // iOS keeps the native slide and swipe-back gesture.
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.android: AppPageTransitionsBuilder(),
        TargetPlatform.macOS: AppPageTransitionsBuilder(),
        TargetPlatform.windows: AppPageTransitionsBuilder(),
        TargetPlatform.linux: AppPageTransitionsBuilder(),
        TargetPlatform.fuchsia: AppPageTransitionsBuilder(),
      },
    ),
  );

  final textTheme = GoogleFonts.poppinsTextTheme(base.textTheme)
      .apply(bodyColor: AppColors.text, displayColor: AppColors.text);

  return base.copyWith(
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.scaffold,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      scrolledUnderElevation: 0,
      iconTheme: IconThemeData(color: AppColors.text),
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      titleTextStyle: textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        fontSize: 18,
        color: AppColors.primary,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: AppColors.border,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        textStyle: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: textTheme.bodyMedium?.copyWith(color: AppColors.faint),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
        borderSide: BorderSide(color: AppColors.primary, width: 1.6),
      ),
    ),
  );
}

/// "1 night", "2 nights". Pass [many] when adding an s is not enough.
String plural(num count, String one, [String? many]) =>
    '$count ${count == 1 ? one : many ?? '${one}s'}';

/// Indian rupee formatting used all over the reference app.
String rupees(num value, {bool decimals = false}) {
  final s = decimals ? value.toStringAsFixed(2) : value.round().toString();
  final parts = s.split('.');
  var intPart = parts[0];
  final neg = intPart.startsWith('-');
  if (neg) intPart = intPart.substring(1);

  String grouped;
  if (intPart.length <= 3) {
    grouped = intPart;
  } else {
    final last3 = intPart.substring(intPart.length - 3);
    var rest = intPart.substring(0, intPart.length - 3);
    final buf = <String>[];
    while (rest.length > 2) {
      buf.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) buf.insert(0, rest);
    grouped = '${buf.join(',')},$last3';
  }
  final tail = parts.length > 1 ? '.${parts[1]}' : '';
  return '${neg ? '-' : ''}₹$grouped$tail';
}

const kMonthNames = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// `Nov 21, 2026`.
String formatDate(DateTime d) =>
    '${kMonthNames[d.month - 1]} ${d.day}, ${d.year}';

/// `NOV 21`, for tight labels.
String shortDate(DateTime d) =>
    '${kMonthNames[d.month - 1].toUpperCase()} ${d.day}';

/// `Nov 21, 2026 • 8:35 PM` — the shape the booking rows use for their
/// `when` label.
String formatWhen(DateTime at) {
  final hour12 = at.hour % 12 == 0 ? 12 : at.hour % 12;
  final minute = at.minute.toString().padLeft(2, '0');
  final meridiem = at.hour < 12 ? 'AM' : 'PM';
  return '${kMonthNames[at.month - 1]} ${at.day}, ${at.year} • '
      '$hour12:$minute $meridiem';
}
