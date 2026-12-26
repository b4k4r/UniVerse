import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Text styles from style.css (base font-size 16px; mobile breakpoint values).
abstract final class UvText {
  static const _base = TextStyle(
    fontFamily: 'Inter',
    color: UvColors.ink,
    fontSize: 16,
    height: 1.25,
    letterSpacing: 0,
  );

  /// `.hero h1` on mobile: 1.85rem.
  static final heroTitle = _base.copyWith(
    fontSize: 29.6,
    height: 1.16,
    letterSpacing: -0.045 * 29.6,
    fontWeight: FontWeight.w700,
  );

  /// `.subhead h1` on mobile: 1.6rem.
  static final pageTitle = _base.copyWith(
    fontSize: 25.6,
    height: 1.16,
    letterSpacing: -0.045 * 25.6,
    fontWeight: FontWeight.w700,
  );

  /// `h2` 1.28rem.
  static final h2 = _base.copyWith(fontSize: 20.5, letterSpacing: -0.025 * 20.5, fontWeight: FontWeight.w700);

  /// `.section-title h2` on mobile: 1.16rem.
  static final section = _base.copyWith(fontSize: 18.6, letterSpacing: -0.025 * 18.6, fontWeight: FontWeight.w700);

  /// `h3` 1rem bold.
  static final h3 = _base.copyWith(fontWeight: FontWeight.w700);

  /// `p` / `.muted`.
  static final p = _base.copyWith(color: UvColors.muted, height: 1.5);

  /// `small` .82rem muted.
  static final small = _base.copyWith(color: UvColors.muted, fontSize: 13.1);

  /// `strong`.
  static final strong = _base.copyWith(fontWeight: FontWeight.w700);

  static final body = _base;
}

/// Material 3 defaults add letter-spacing (0.1–0.5) and a 14px body; CSS uses
/// `letter-spacing: normal` and a 16px base. Every inherited style is reset so
/// text measures exactly like the legacy web app (e.g. tile titles don't wrap).
TextTheme _textTheme() {
  TextStyle? f(TextStyle? x) => x?.copyWith(letterSpacing: 0, color: UvColors.ink, fontFamily: 'Inter');
  final t = Typography.material2021().black;
  return TextTheme(
    displayLarge: f(t.displayLarge),
    displayMedium: f(t.displayMedium),
    displaySmall: f(t.displaySmall),
    headlineLarge: f(t.headlineLarge),
    headlineMedium: f(t.headlineMedium),
    headlineSmall: f(t.headlineSmall),
    titleLarge: f(t.titleLarge),
    titleMedium: f(t.titleMedium),
    titleSmall: f(t.titleSmall),
    bodyLarge: f(t.bodyLarge)?.copyWith(fontSize: 16, height: 1.25),
    bodyMedium: f(t.bodyMedium)?.copyWith(fontSize: 16, height: 1.25),
    bodySmall: f(t.bodySmall),
    labelLarge: f(t.labelLarge),
    labelMedium: f(t.labelMedium),
    labelSmall: f(t.labelSmall),
  );
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: UvColors.indigo,
    primary: UvColors.indigo,
    surface: UvColors.cream,
    onSurface: UvColors.ink,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    colorScheme: scheme,
    scaffoldBackgroundColor: UvColors.cream,
    textTheme: _textTheme(),
    splashFactory: InkSparkle.splashFactory,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: UvColors.paper,
      isDense: true,
      contentPadding: const EdgeInsets.all(11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: UvColors.inputBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: UvColors.inputBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: UvColors.indigo, width: 2),
      ),
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: UvColors.indigo),
  );
}
