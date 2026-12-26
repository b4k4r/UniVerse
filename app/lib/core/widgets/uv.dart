import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import '../theme/tokens.dart';

/// Widget equivalents of the legacy HTML helpers in app.js (`btn`, `section`,
/// `tile`, `metric`, `empty`, `list`, `subhead`, `tabs`, `itemRow`, `mini`)
/// and their style.css rules. Values follow the ≤760px (phone) breakpoint.

const gap = SizedBox(height: 10, width: 10);

/// `.hero` — gradient banner with the ✳ watermark.
class UvHero extends StatelessWidget {
  const UvHero({super.key, required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      constraints: const BoxConstraints(minHeight: 115),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(27),
        gradient: const LinearGradient(
          // CSS 120deg ≈ from left/top-left to right/bottom-right.
          begin: Alignment(-1, -0.58),
          end: Alignment(1, 0.58),
          colors: [UvColors.heroA, UvColors.heroB, UvColors.heroC],
          stops: [0, .55, 1],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // `.hero:after{content:"✳";color:#fff8}`. Drawn rather than typed:
          // Android renders U+2733 with the colour-emoji font, ignoring color/VS15.
          const Positioned(
            right: 56 - 36,
            top: 45 - 36,
            child: CustomPaint(size: Size(72, 72), painter: _HeroMark()),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FractionallySizedBox(widthFactor: .85, child: Text(title, style: UvText.heroTitle)),
                const SizedBox(height: 6),
                Text(subtitle, style: UvText.p),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroMark extends CustomPainter {
  const _HeroMark({this.color = UvColors.heroMark, this.stroke = 4.5});
  final Color color;
  final double stroke;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 2;
    final d = r * 0.7071;
    // One path, stroked once, so crossings don't double the alpha.
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx, c.dy + r)
      ..moveTo(c.dx - r, c.dy)
      ..lineTo(c.dx + r, c.dy)
      ..moveTo(c.dx - d, c.dy - d)
      ..lineTo(c.dx + d, c.dy + d)
      ..moveTo(c.dx + d, c.dy - d)
      ..lineTo(c.dx - d, c.dy + d);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// `section(title, action, label)` — heading with optional link button.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.onAction, this.actionLabel = 'View all'});
  final String title;
  final VoidCallback? onAction;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 11),
      child: Row(
        children: [
          Expanded(child: Text(title, style: UvText.section)),
          if (onAction != null) UvButton.link(actionLabel, onAction),
        ],
      ),
    );
  }
}

enum UvButtonKind { primary, secondary, link, back }

/// `btn(label, action, cls)` — `.primary`, `.secondary`, `.link`, `.back`.
class UvButton extends StatelessWidget {
  const UvButton(this.label, this.onTap, {super.key, this.kind = UvButtonKind.primary, this.full = false});
  const UvButton.secondary(this.label, this.onTap, {super.key, this.full = false}) : kind = UvButtonKind.secondary;
  const UvButton.link(this.label, this.onTap, {super.key}) : kind = UvButtonKind.link, full = false;
  const UvButton.back(this.onTap, {super.key}) : label = '‹', kind = UvButtonKind.back, full = false;

  final String label;
  final VoidCallback? onTap;
  final UvButtonKind kind;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    switch (kind) {
      case UvButtonKind.link:
        return InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Text(
              label,
              style: const TextStyle(color: UvColors.indigo, fontWeight: FontWeight.w700, fontSize: 14.1),
            ),
          ),
        );
      case UvButtonKind.back:
        return Semantics(
          button: true,
          label: 'Back',
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: const SizedBox(
              width: 38,
              height: 44,
              child: Center(
                child: Text('‹', style: TextStyle(fontSize: 30, color: UvColors.ink, height: 1)),
              ),
            ),
          ),
        );
      case UvButtonKind.primary:
      case UvButtonKind.secondary:
        final primary = kind == UvButtonKind.primary;
        final btn = Opacity(
          opacity: disabled ? .55 : 1,
          child: Material(
            color: primary ? UvColors.indigo : UvColors.secondary,
            borderRadius: BorderRadius.circular(UvRadius.button),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(UvRadius.button),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  child: Row(
                    mainAxisSize: full ? MainAxisSize.max : MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: primary ? Colors.white : UvColors.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        return full ? SizedBox(width: double.infinity, child: btn) : btn;
    }
  }
}

/// `tile(title, desc, icon, color, act)`.
class Tile extends StatelessWidget {
  const Tile({super.key, required this.title, this.desc, this.icon, required this.tone, this.onTap, this.child});
  final String title;
  final String? desc;
  final String? icon;
  final Color tone;
  final VoidCallback? onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tone,
      borderRadius: BorderRadius.circular(UvRadius.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 98),
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                // `✳` would render as the colour emoji on Android (see UvHero).
                if (icon == '✳')
                  const SizedBox(
                    height: 28.8,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: CustomPaint(
                        size: Size(19, 19),
                        painter: _HeroMark(color: UvColors.ink, stroke: 1.6),
                      ),
                    ),
                  )
                else
                  Text(icon!, style: const TextStyle(fontSize: 24, height: 1.2)),
                const SizedBox(height: 8),
              ],
              Text(title, style: UvText.strong),
              if (desc != null && desc!.isNotEmpty) ...[const SizedBox(height: 8), Text(desc!, style: UvText.small)],
              ?child,
            ],
          ),
        ),
      ),
    );
  }
}

/// `metric(title, n, color, act)`.
class MetricTile extends StatelessWidget {
  const MetricTile({super.key, required this.title, required this.value, required this.tone, this.onTap});
  final String title;
  final Object value;
  final Color tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tile(
      title: title,
      tone: tone,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          '$value',
          style: const TextStyle(
            fontSize: 32,
            height: 1,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.9,
            color: UvColors.ink,
          ),
        ),
      ),
    );
  }
}

/// `.grid` — two equal columns; cells in a row share the tallest height.
class UvGrid extends StatelessWidget {
  const UvGrid({super.key, required this.children, this.columns = 2, this.spacing = 10});
  final List<Widget> children;
  final int columns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final cells = <Widget>[];
      for (var c = 0; c < columns; c++) {
        if (c > 0) cells.add(SizedBox(width: spacing));
        final idx = i + c;
        cells.add(Expanded(child: idx < children.length ? children[idx] : const SizedBox()));
      }
      if (rows.isNotEmpty) rows.add(SizedBox(height: spacing));
      rows.add(
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
        ),
      );
    }
    return Column(children: rows);
  }
}

/// `empty(text)` — dashed placeholder.
class EmptyState extends StatelessWidget {
  const EmptyState(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedBorder(),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: UvColors.emptyBg, borderRadius: BorderRadius.circular(16)),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: UvText.body.copyWith(color: UvColors.muted),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = UvColors.emptyBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)));
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 6) {
        canvas.drawPath(metric.extractPath(d, d + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// `list(x)` — vertical stack with 9px gaps. Shows [empty] when no children.
class UvList extends StatelessWidget {
  const UvList({super.key, required this.children, this.empty});
  final List<Widget> children;
  final String? empty;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty && empty != null) return EmptyState(empty!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 9), children[i]],
      ],
    );
  }
}

/// `itemRow(title, detail, actions, cls, icon)` / `.item`.
class ItemRow extends StatelessWidget {
  const ItemRow({
    super.key,
    required this.title,
    this.details = const [],
    this.actions = const [],
    this.icon,
    this.leading,
    this.done = false,
  });
  final String title;
  final List<Widget> details;
  final List<Widget> actions;
  final String? icon;
  final Widget? leading;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        // Legacy passes a colour class (`item lav`), but `.item{background:paper}`
        // comes later in style.css and wins, so rows always render paper/white.
        color: done ? UvColors.itemDone : UvColors.paper,
        border: Border.all(color: UvColors.line),
        borderRadius: BorderRadius.circular(UvRadius.item),
      ),
      child: _ItemScope(
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 9)],
            if (icon != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: UvColors.lav, borderRadius: BorderRadius.circular(12)),
                child: Text(icon!, style: const TextStyle(fontSize: 20, height: 1.1)),
              ),
              const SizedBox(width: 9),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: UvText.strong),
                  ...details,
                ],
              ),
            ),
            for (final a in actions) ...[const SizedBox(width: 9), a],
          ],
        ),
      ),
    );
  }
}

/// Muted small detail line inside an item.
class Small extends StatelessWidget {
  const Small(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(text, style: UvText.small);
}

/// `.article` paragraph (pre-wrap).
class Article extends StatelessWidget {
  const Article(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) => Text(text, style: style ?? UvText.p, softWrap: true);
}

/// `mini(label, action)` — ✎ edit, × delete, ↗ open.
class MiniButton extends StatelessWidget {
  const MiniButton(this.label, this.onTap, {super.key});
  final String label;
  final VoidCallback onTap;

  static const _glyphs = {'Edit': '✎', 'Delete': '×', 'Open': '↗'};

  @override
  Widget build(BuildContext context) {
    // CSS styles `.item .mini` only; elsewhere (doubt/mark/poll cards) the
    // button keeps the global reset: no background, inherited 16px text.
    final inItem = context.getInheritedWidgetOfExactType<_ItemScope>() != null;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true, // label comes from the Tooltip
        child: Material(
          color: inItem ? UvColors.mini : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: SizedBox(
                width: 22,
                height: 22,
                child: Center(
                  child: Text(
                    _glyphs[label] ?? label,
                    style: TextStyle(fontSize: inItem ? 17 : 16, height: 1, color: UvColors.ink),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Marks descendants as inside `.item` (see [MiniButton]).
class _ItemScope extends InheritedWidget {
  const _ItemScope({required super.child});
  @override
  bool updateShouldNotify(_ItemScope oldWidget) => false;
}

/// `.check` toggle used for tasks and bucket list.
class CheckBox extends StatelessWidget {
  const CheckBox({super.key, required this.done, required this.onTap, this.label = 'Toggle completion'});
  final bool done;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      checked: done,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 31,
          height: 31,
          decoration: BoxDecoration(
            color: done ? UvColors.indigo : null,
            border: Border.all(color: done ? UvColors.indigo : UvColors.checkBorder, width: 2),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: done ? const Text('✓', style: TextStyle(color: Colors.white, fontSize: 18, height: 1)) : null,
        ),
      ),
    );
  }
}

/// `subhead(title, back)`.
class Subhead extends StatelessWidget {
  const Subhead(this.title, {super.key, required this.onBack});
  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          UvButton.back(onBack),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: UvText.pageTitle)),
        ],
      ),
    );
  }
}

/// `tabs(options, active, func)` — segmented control.
class UvTabs extends StatelessWidget {
  const UvTabs({super.key, required this.options, required this.active, required this.onSelect});
  final List<String> options;
  final String active;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: UvColors.tabsBg, borderRadius: BorderRadius.circular(13)),
      child: LayoutBuilder(
        builder: (context, c) {
          final buttons = [
            for (final o in options) _TabButton(label: o, active: o == active, onTap: () => onSelect(o)),
          ];
          // Like `overflow-x:auto` + `flex:1`: fill the width, scroll if too many.
          final minWidth = options.length * 62.0;
          if (minWidth <= c.maxWidth) {
            return Row(
              children: [
                for (var i = 0; i < buttons.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(child: buttons[i]),
                ],
              ],
            );
          }
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < buttons.length; i++) ...[if (i > 0) const SizedBox(width: 6), buttons[i]],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? UvColors.indigo : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              color: active ? Colors.white : UvColors.muted,
              fontWeight: FontWeight.w700,
              fontSize: 14.4,
            ),
          ),
        ),
      ),
    );
  }
}

/// `.notice` banner.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.error = false});
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(
        color: error ? UvColors.peach : UvColors.notice,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Text(text, style: TextStyle(fontSize: 13.6, height: 1.5, color: error ? UvColors.ink : UvColors.indigo)),
    );
  }
}

/// `.card`.
class UvCard extends StatelessWidget {
  const UvCard({super.key, required this.child, this.tone, this.padding = const EdgeInsets.all(14), this.margin});
  final Widget child;
  final Color? tone;
  final EdgeInsets padding;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: tone ?? UvColors.paper,
        border: Border.all(color: UvColors.line),
        borderRadius: BorderRadius.circular(UvRadius.card),
        boxShadow: const [BoxShadow(color: UvColors.shadow, offset: Offset(0, 5), blurRadius: 20)],
      ),
      child: child,
    );
  }
}

/// `.chip`.
class UvChip extends StatelessWidget {
  const UvChip(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
      decoration: BoxDecoration(color: UvColors.chip, borderRadius: BorderRadius.circular(999)),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12.8, fontWeight: FontWeight.w600, color: UvColors.ink),
      ),
    );
  }
}

/// `.bar` progress bar (0..1).
class ProgressBar extends StatelessWidget {
  const ProgressBar(this.value, {super.key});
  final double value;
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 9,
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(color: UvColors.barBg, borderRadius: BorderRadius.circular(999)),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: value.isFinite ? value.clamp(0, 1) : 0,
        child: Container(
          decoration: BoxDecoration(color: UvColors.barFill, borderRadius: BorderRadius.circular(999)),
        ),
      ),
    );
  }
}

/// `.row` — wrapping horizontal group with 10px gaps.
class Wrap10 extends StatelessWidget {
  const Wrap10({super.key, required this.children, this.top = 0});
  final List<Widget> children;
  final double top;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top),
    child: Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: children),
  );
}

/// `.label` field caption.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 6),
    child: Text(
      text,
      style: const TextStyle(fontSize: 14.1, color: UvColors.muted, fontWeight: FontWeight.w600),
    ),
  );
}
