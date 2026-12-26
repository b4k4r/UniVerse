import 'package:material_ui/material_ui.dart';

/// Design tokens ported 1:1 from legacy/dist/style.css (`:root` variables and
/// the ≤760px mobile breakpoint, which is what Android phones render).
abstract final class UvColors {
  static const cream = Color(0xFFFAF7F0);
  static const paper = Color(0xFFFFFDF9);
  static const lav = Color(0xFFC9C5F4);
  static const sage = Color(0xFFC4DDCC);
  static const blue = Color(0xFFCCDFF1);
  static const peach = Color(0xFFF3D4C1);
  static const yellow = Color(0xFFF4E3B5);
  static const indigo = Color(0xFF504B81);
  static const ink = Color(0xFF26233E);
  static const muted = Color(0xFF716D82);
  static const line = Color(0xFFE5E0D8);

  // One-off colours used by specific components in style.css.
  static const itemDone = Color(0xFFE0EFE3);
  static const mini = Color(0xFFF0ECE5);
  static const checkBorder = Color(0xFF88849E);
  static const secondary = Color(0xFFECE8DE);
  static const emptyBorder = Color(0xFFC9C2D0);
  static const emptyBg = Color(0x88FFFFFF);
  static const tabsBg = Color(0xFFEEEAE2);
  static const barBg = Color(0xFFE9E3EF);
  static const barFill = Color(0xFF73A581);
  static const inputBorder = Color(0xFFD6D0DF);
  static const notice = Color(0xFFECE8F7);
  static const chip = Color(0xFFEEEAF7);
  static const toast = Color(0xFF29253F);
  static const backdrop = Color(0x7029253F);
  static const navBg = Color(0xF5FFFDF9);
  static const calcDisplay = Color(0xFFEAE5DF);
  static const calcKey = Color(0xFFEEE8DD);
  static const sudokuBorder = Color(0xFFBCB6CC);
  static const chartEmpty = Color(0xFFE8E3ED);
  static const photoBg = Color(0xFFE9E3EB);
  static const heroA = Color(0xFFF5E6CE);
  static const heroB = Color(0xFFEEEDF9);
  static const heroC = Color(0xFFDBE9DF);
  static const heroMark = Color(0x88FFFFFF);
  static const shadow = Color(0x0934304C);
  static const fabShadow = Color(0x44504B81);
}

/// Subject / tile colours. Keys match the legacy data values.
enum UvTone {
  lav(UvColors.lav, 'Lavender'),
  sage(UvColors.sage, 'Sage'),
  blue(UvColors.blue, 'Mist blue'),
  peach(UvColors.peach, 'Peach'),
  yellow(UvColors.yellow, 'Butter yellow');

  const UvTone(this.color, this.label);
  final Color color;
  final String label;

  static UvTone parse(String? v) =>
      UvTone.values.firstWhere((t) => t.name == v, orElse: () => UvTone.lav);
}

/// Expense chart colours (`colorHex` in app.js).
const chartColors = [
  Color(0xFFB3A9EB),
  Color(0xFFA7C8AE),
  Color(0xFFA6C8E5),
  Color(0xFFE8B99C),
  Color(0xFFE4CF92),
  Color(0xFFA8A2CA),
];

abstract final class UvRadius {
  static const card = 20.0;
  static const item = 15.0;
  static const button = 13.0;
}
