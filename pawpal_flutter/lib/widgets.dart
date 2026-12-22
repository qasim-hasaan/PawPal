// Building blocks shared by every screen, ported from ui.mjs, charts.mjs and the matching CSS.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'logic/care.dart';
import 'logic/format.dart';
import 'logic/insights.dart';
import 'state.dart';
import 'theme.dart';

// ---------- layout helpers ----------

double screenWidth(BuildContext context) => MediaQuery.sizeOf(context).width;
bool isNarrow(BuildContext context) => screenWidth(context) <= 640;

/// The page's accent tone (mint on Today, peach on Calendar, and so on).
class Accent extends InheritedWidget {
  const Accent({super.key, required this.tone, required super.child});
  final String tone;
  static (Color, Color) of(BuildContext context) =>
      context.pal.tone(context.dependOnInheritedWidgetOfExactType<Accent>()?.tone ?? 'mint');
  @override
  bool updateShouldNotify(Accent old) => old.tone != tone;
}

class Gap extends StatelessWidget {
  const Gap(this.size, {super.key});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size);
}

/// Lays children out in [columns] equal columns, wrapping into rows.
class Grid extends StatelessWidget {
  const Grid({super.key, required this.columns, required this.children, this.gap = 12, this.runGap});
  final int columns;
  final List<Widget> children;
  final double gap;
  final double? runGap;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final cells = children.sublist(i, math.min(i + columns, children.length));
      rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var j = 0; j < columns; j++) ...[
          if (j > 0) SizedBox(width: gap),
          Expanded(child: j < cells.length ? cells[j] : const SizedBox()),
        ],
      ]));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < rows.length; i++) ...[if (i > 0) SizedBox(height: runGap ?? gap), rows[i]],
    ]);
  }
}

// ---------- text ----------

class H1 extends StatelessWidget {
  const H1(this.text, {super.key, this.color, this.size});
  final String text;
  final Color? color;
  final double? size;
  @override
  Widget build(BuildContext context) {
    final fluid = (21.6 + .017 * screenWidth(context)).clamp(29.6, 40.8).toDouble();
    return Semantics(header: true, child: Text(text, style: designTitleStyle(size ?? (fluid + 5), color: color ?? context.pal.ink)));
  }
}

class H2 extends StatelessWidget {
  const H2(this.text, {super.key, this.color, this.size = 24});
  final String text;
  final Color? color;
  final double size;
  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: designTitleStyle(size, color: color ?? context.pal.ink)));
}

class H3 extends StatelessWidget {
  const H3(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: sansStyle(16, weight: FontWeight.w700, color: color ?? context.pal.ink, height: 1.3)));
}

class Muted extends StatelessWidget {
  const Muted(this.text, {super.key, this.size = 16, this.color});
  final String text;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => Text(text, style: sansStyle(size, color: color ?? context.pal.ink2));
}

class Lede extends StatelessWidget {
  const Lede(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Text(text, style: sansStyle(16.8, color: color ?? context.pal.ink2, height: 1.55)),
      );
}

/// A big serif number with a smaller label: "3 pets".
class Glance extends StatelessWidget {
  const Glance(this.items, {super.key, this.color});
  final List<(int, String, String)> items;
  final Color? color;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 22, runSpacing: 6, children: [
        for (final (n, one, many) in items)
          Text.rich(TextSpan(children: [
            TextSpan(text: '$n ', style: serifStyle(21.6, color: color ?? context.pal.ink)),
            TextSpan(text: n == 1 ? one : many, style: sansStyle(16, color: color ?? context.pal.ink)),
          ])),
      ]);
}

// ---------- buttons ----------

/// Shrinks slightly while pressed, like the web app's :active style.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child});
  final Widget child;
  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> with SingleTickerProviderStateMixin {
  // Squashes on a spring while pressed and bounces back on release, keeping its speed.
  late final _c = AnimationController.unbounded(vsync: this, value: 1);

  void _to(double target, SpringDescription spring) {
    if (AppScope.maybeReduced(context)) return;
    _c.animateWith(SpringSimulation(spring, _c.value, target, _c.velocity));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _to(.94, Springs.expressiveFastSpatial),
        onPointerUp: (_) => _to(1, Springs.expressiveFastSpatial),
        onPointerCancel: (_) => _to(1, Springs.expressiveFastSpatial),
        child: ScaleTransition(scale: _c, child: widget.child),
      );
}

enum BtnStyle { primary, outline, danger }

class Btn extends StatelessWidget {
  const Btn(this.label, {super.key, this.onPressed, this.icon, this.style = BtnStyle.outline, this.small = false, this.large = false, this.semanticLabel});
  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final BtnStyle style;
  final bool small, large;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (accent, _) = Accent.of(context);
    final (bg, fg, border) = switch (style) {
      BtnStyle.primary => (p.pine, p.onPine, Colors.transparent),
      BtnStyle.danger => (p.errorBg, p.error, p.error.withValues(alpha: .35)),
      BtnStyle.outline => (p.paper, p.ink, p.lineStrong),
    };
    final height = large ? 52.0 : small ? 40.0 : 44.0;
    final button = TextButton(
      onPressed: onPressed,
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(height, height)),
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: large ? 22 : small ? 12 : 16, vertical: 8)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(999))),
        backgroundColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.hovered)) {
            return style == BtnStyle.outline ? accent : style == BtnStyle.primary ? Color.lerp(p.pine, p.ink, .12) : bg;
          }
          return bg;
        }),
        foregroundColor: WidgetStatePropertyAll(fg),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        side: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.focused)
            ? BorderSide(color: p.forest, width: 3)
            : BorderSide(color: s.contains(WidgetState.hovered) && style == BtnStyle.outline ? Colors.transparent : border)),
        textStyle: WidgetStatePropertyAll(sansStyle(large ? 16 : small ? 14 : 15, weight: FontWeight.w600, height: 1.2)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[PawIcon(icon!, size: 19, color: fg), const SizedBox(width: 8)],
        Flexible(child: Text(label, style: TextStyle(color: fg), semanticsLabel: semanticLabel)),
      ]),
    );
    return PressScale(child: Opacity(opacity: onPressed == null ? .6 : 1, child: button));
  }
}

/// Underlined text button, like .link-button and .text-link.
class LinkBtn extends StatelessWidget {
  const LinkBtn(this.label, {super.key, required this.onPressed, this.icon, this.underline = true});
  final String label;
  final VoidCallback onPressed;
  final String? icon;
  final bool underline;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return TextButton(
      onPressed: onPressed,
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4)),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        foregroundColor: WidgetStatePropertyAll(p.forest),
        side: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.focused) ? BorderSide(color: p.forest, width: 3) : BorderSide.none),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[PawIcon(icon!, size: 18, color: p.forest), const SizedBox(width: 6)],
        Text(label,
            style: sansStyle(15, weight: FontWeight.w600, color: p.forest).copyWith(
                decoration: underline ? TextDecoration.underline : null, decorationColor: p.forest)),
      ]),
    );
  }
}

class IconBtn extends StatelessWidget {
  const IconBtn(this.icon, {super.key, required this.label, required this.onPressed, this.quiet = false, this.current = false, this.badge, this.size = 44, this.dashed = false, this.color, this.glyph});
  final String icon, label;
  final VoidCallback onPressed;
  final bool quiet, current, dashed;
  final int? badge;
  final double size;
  final Color? color;
  final Widget? glyph;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (accent, accentInk) = Accent.of(context);
    final button = IconButton(
      onPressed: onPressed,
      tooltip: label,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tight(Size.square(size)),
      style: ButtonStyle(
        shape: const WidgetStatePropertyAll(CircleBorder()),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        backgroundColor: WidgetStateProperty.resolveWith((s) =>
            current ? accent : s.contains(WidgetState.hovered) ? accent : quiet || dashed ? Colors.transparent : p.paper),
        side: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.focused)
            ? BorderSide(color: p.forest, width: 3)
            : quiet || dashed || current || s.contains(WidgetState.hovered)
                ? BorderSide.none
                : BorderSide(color: p.line)),
      ),
      icon: glyph ?? PawIcon(icon, color: color ?? (current ? accentInk : quiet ? p.ink2 : p.ink)),
    );
    return PressScale(
      child: Stack(clipBehavior: Clip.none, children: [
        if (dashed) Positioned.fill(child: CustomPaint(painter: DashedBorder(color: color ?? p.ink2, radius: size / 2))),
        Semantics(label: badge != null && badge! > 0 ? '$label, $badge unread' : label, excludeSemantics: true, button: true, onTap: onPressed, child: button),
        if (badge != null && badge! > 0)
          Positioned(
            top: -3,
            right: -3,
            child: ExcludeSemantics(
              child: Container(
                constraints: const BoxConstraints(minWidth: 20),
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(color: p.forest, borderRadius: BorderRadius.circular(99)),
                alignment: Alignment.center,
                child: Text(badge! > 9 ? '9+' : '$badge', style: sansStyle(11.2, weight: FontWeight.w700, color: p.onPine, height: 1)),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Pressed-state buttons in a row: views, units, ranges.
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.options, required this.value, required this.onChanged, required this.label, this.translucent = false});
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;
  final String label;
  final bool translucent;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      container: true,
      label: label,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: translucent ? p.paper.withValues(alpha: .7) : p.paper,
          border: Border.all(color: translucent ? p.lilacInk.withValues(alpha: .15) : p.line),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Wrap(spacing: 2, children: [
          for (final entry in options.entries)
            Semantics(
              selected: entry.key == value,
              child: TextButton(
                onPressed: () => onChanged(entry.key),
                style: ButtonStyle(
                  minimumSize: const WidgetStatePropertyAll(Size(44, 38)),
                  padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
                  shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
                  overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                  backgroundColor: WidgetStatePropertyAll(entry.key == value ? p.pine : Colors.transparent),
                  side: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.focused) ? BorderSide(color: p.forest, width: 3) : BorderSide.none),
                ),
                child: Text(entry.value, style: sansStyle(14, weight: FontWeight.w600, color: entry.key == value ? p.onPine : p.ink2)),
              ),
            ),
        ]),
      ),
    );
  }
}

// ---------- tiles, heads, empty states ----------

class Tile extends StatelessWidget {
  const Tile(this.icon, {super.key, this.tone = 'mint', this.size = 40});
  final String icon, tone;
  final double size;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = context.pal.tone(tone);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * .325)),
        alignment: Alignment.center,
        child: PawIcon(icon, size: size * .52, color: fg),
      ),
    );
  }
}

class SectionHead extends StatelessWidget {
  const SectionHead(this.title, {super.key, this.actions = const [], this.color});
  final String title;
  final List<Widget> actions;
  final Color? color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          Expanded(child: H2(title, color: color)),
          for (final (i, action) in actions.indexed) ...[if (i > 0) const Gap(8), action],
        ]),
      );
}

class PageHead extends StatelessWidget {
  const PageHead(this.title, {super.key, this.lede, this.actions = const []});
  final String title;
  final String? lede;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          H1(title),
          if (lede != null) ...[const Gap(8), Lede(lede!)],
          if (actions.isNotEmpty) ...[const Gap(14), Wrap(spacing: 10, runSpacing: 10, children: actions)],
        ]),
      );
}

class DashedBorder extends CustomPainter {
  DashedBorder({required this.color, this.radius = 24, this.width = 1.5, this.dash = 6, this.gap = 5});
  final Color color;
  final double radius, width, dash, gap;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).deflate(width / 2);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    canvas.drawPath(dashed(Path()..addRRect(rect), dash, gap), paint);
  }

  @override
  bool shouldRepaint(DashedBorder old) => old.color != color || old.radius != radius;
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.body, this.pet, this.showArt = true, this.mood = 'curious', this.actionLabel, this.onAction, this.icon = 'plus'});
  final String title, body, mood, icon;
  final Json? pet;
  final bool showArt;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final narrow = isNarrow(context);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Semantics(header: true, child: Text(title, style: serifStyle(19.2, color: p.ink))),
      const Gap(4),
      Text(body, style: sansStyle(16, color: p.ink2)),
      if (actionLabel != null && onAction != null) ...[const Gap(12), Btn(actionLabel!, icon: icon, onPressed: onAction)],
    ]);
    final art = Companion(pet: pet, mood: mood, size: narrow ? 80 : 96);
    return CustomPaint(
      painter: DashedBorder(color: p.lineStrong),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: !showArt
            ? text
            : narrow
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [art, const Gap(18), text])
                : Row(children: [art, const Gap(18), Expanded(child: text)]),
      ),
    );
  }
}

/// A row in a date list: tile, title and detail, and an optional trailing widget.
class DateRow extends StatelessWidget {
  const DateRow({super.key, required this.icon, required this.tone, required this.title, required this.detail, this.trailing});
  final String icon, tone, title, detail;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Tile(icon, tone: tone, size: 36),
          const Gap(12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: sansStyle(15.2, weight: FontWeight.w700, color: context.pal.ink)),
              Muted(detail, size: 13.8),
            ]),
          ),
          ?trailing,
        ]),
      );
}

/// A top-ruled section, like .panel blocks separated by a line.
class RuledPanel extends StatelessWidget {
  const RuledPanel({super.key, required this.child, this.top = 16});
  final Widget child;
  final double top;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: EdgeInsets.only(top: top),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: context.pal.line))),
        child: child,
      );
}

/// A coloured card (tone background, large radius).
class ToneCard extends StatelessWidget {
  const ToneCard({super.key, required this.tone, required this.child, this.radius = 26, this.padding});
  final String tone;
  final Widget child;
  final double radius;
  final EdgeInsets? padding;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = context.pal.tone(tone);
    final pad = (screenWidth(context) * .024).clamp(16, 26).toDouble();
    return Container(
      width: double.infinity,
      padding: padding ?? EdgeInsets.all(pad),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(radius)),
      child: DefaultTextStyle.merge(style: TextStyle(color: fg), child: child),
    );
  }
}

/// Label and value pairs, like the profile's facts list.
class FactsList extends StatelessWidget {
  const FactsList(this.items, {super.key});
  final List<(String, String)> items;
  @override
  Widget build(BuildContext context) {
    final narrow = isNarrow(context);
    final p = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (label, value) in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: narrow
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Muted(label), Text(value)])
              : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 152, child: Text(label, style: sansStyle(16, color: p.ink2))),
                  const Gap(10),
                  Expanded(child: Text(value)),
                ]),
        ),
    ]);
  }
}

// ---------- the care timeline and its leash ----------

class LeashEntry {
  const LeashEntry({required this.id, required this.builder, this.node = true, this.walked = false});
  final String id;
  final bool node, walked;
  final Widget Function(GlobalKey? nodeKey) builder;
}

/// A column whose node dots are joined by the PawPath leash: dotted ahead, solid where walked.
class LeashColumn extends StatefulWidget {
  const LeashColumn({super.key, required this.entries, this.gap = 10, this.fresh});
  final List<LeashEntry> entries;
  final double gap;

  /// The entry whose walked segment should draw itself in.
  final String? fresh;
  @override
  State<LeashColumn> createState() => _LeashColumnState();
}

class _LeashColumnState extends State<LeashColumn> with SingleTickerProviderStateMixin {
  final _keys = <String, GlobalKey>{};
  List<(String, Offset)> _centers = const [];
  late final AnimationController _draw = AnimationController(vsync: this, duration: Motion.progress, value: 1);
  String? _drawing;

  @override
  void didUpdateWidget(LeashColumn old) {
    super.didUpdateWidget(old);
    final fresh = widget.fresh;
    final walkedNow = widget.entries.where((e) => e.id == fresh && e.walked).isNotEmpty;
    final walkedBefore = old.entries.where((e) => e.id == fresh && e.walked).isNotEmpty;
    if (fresh != null && walkedNow && !walkedBefore && !AppScope.maybeReduced(context)) {
      _drawing = fresh;
      _draw.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  void _measure(Duration _) {
    if (!mounted) return;
    final me = context.findRenderObject() as RenderBox?;
    if (me == null || !me.hasSize) return;
    final centers = <(String, Offset)>[];
    for (final entry in widget.entries.where((e) => e.node)) {
      final box = _keys[entry.id]?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached || !box.hasSize) continue;
      centers.add((entry.id, box.localToGlobal(box.size.center(Offset.zero), ancestor: me)));
    }
    var same = centers.length == _centers.length;
    for (var i = 0; same && i < centers.length; i++) {
      same = centers[i].$1 == _centers[i].$1 && (centers[i].$2 - _centers[i].$2).distanceSquared < .25;
    }
    if (!same) setState(() => _centers = centers);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback(_measure);
    final ids = widget.entries.map((e) => e.id).toSet();
    _keys.removeWhere((id, _) => !ids.contains(id));
    final walked = {for (final e in widget.entries) e.id: e.walked};
    return Stack(children: [
      Positioned.fill(
        child: AnimatedBuilder(
          animation: _draw,
          builder: (context, _) => CustomPaint(
            painter: _LeashPainter(_centers, walked, _drawing, _draw.value, context.pal),
          ),
        ),
      ),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < widget.entries.length; i++) ...[
          if (i > 0) SizedBox(height: widget.gap),
          KeyedSubtree(
            key: ValueKey(widget.entries[i].id),
            child: widget.entries[i].builder(widget.entries[i].node ? _keys.putIfAbsent(widget.entries[i].id, GlobalKey.new) : null),
          ),
        ],
      ]),
    ]);
  }
}

class _LeashPainter extends CustomPainter {
  _LeashPainter(this.centers, this.walked, this.fresh, this.progress, this.p);
  final List<(String, Offset)> centers;
  final Map<String, bool> walked;
  final String? fresh;
  final double progress;
  final Palette p;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 1; i < centers.length; i++) {
      final (id, a) = centers[i - 1];
      final b = centers[i].$2;
      final sway = i.isEven ? -7.0 : 7.0;
      final gap = b.dy - a.dy;
      final path = Path()
        ..moveTo(a.dx, a.dy + 9)
        ..cubicTo(a.dx + sway, a.dy + gap * .4, b.dx - sway, b.dy - gap * .4, b.dx, b.dy - 9);
      canvas.drawPath(dashed(path, .01, 8.5), strokePaint(p.leashAhead, 3));
      if (walked[id] == true) canvas.drawPath(id == fresh ? partial(path, progress) : path, strokePaint(p.leash, 3));
    }
  }

  @override
  bool shouldRepaint(_LeashPainter old) => true;
}

/// The round marker on the leash for one occurrence.
class LeashNode extends StatefulWidget {
  const LeashNode({super.key, required this.status, this.pop = false, this.size = 24, this.fill, this.border});
  final String status;
  final bool pop;
  final double size;
  final Color? fill, border;
  @override
  State<LeashNode> createState() => _LeashNodeState();
}

class _LeashNodeState extends State<LeashNode> with SingleTickerProviderStateMixin {
  late final _pop = AnimationController(vsync: this, duration: Motion.celebrate);

  @override
  void didUpdateWidget(LeashNode old) {
    super.didUpdateWidget(old);
    if (widget.pop && !old.pop && !AppScope.maybeReduced(context)) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final done = widget.status == 'done';
    final skipped = widget.status == 'skipped';
    final borderColor = widget.border ?? (done ? p.leash : widget.status == 'overdue' ? p.overdue : p.leashAhead);
    final node = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: widget.fill ?? (done ? p.leash : p.ground),
        border: skipped ? null : Border.all(color: borderColor, width: 2.5),
      ),
      alignment: Alignment.center,
      child: done
          ? PawIcon('check', size: 14, stroke: 3, color: p.onPine)
          : skipped
              ? PawIcon('skip', size: 14, stroke: 3, color: p.ink2)
              : null,
    );
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _pop,
        builder: (context, child) {
          final t = _pop.value;
          final scale = t == 0 || t == 1 ? 1.0 : t < .35 ? 1 + .35 * Motion.spring.transform(t / .35) : 1.35 - .35 * Motion.easeOut.transform((t - .35) / .65);
          return Transform.scale(scale: scale, child: child);
        },
        child: skipped ? CustomPaint(foregroundPainter: DashedBorder(color: borderColor, radius: widget.size / 2, width: 2.5, dash: 3, gap: 3), child: node) : node,
      ),
    );
  }
}

const _statusText = {'done': ('check', 'Done'), 'skipped': ('skip', 'Skipped'), 'overdue': ('clock', 'Overdue')};

/// One occurrence on a timeline. [day] is the day being shown.
class TaskRow extends StatelessWidget {
  const TaskRow({super.key, required this.row, required this.day, this.nodeKey, this.showPet = false, this.onOpen});
  final CareRow row;
  final String day;
  final GlobalKey? nodeKey;
  final bool showPet;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final narrow = isNarrow(context);
    final tight = screenWidth(context) <= 380;
    final reminder = row.reminder;
    final category = categories[reminder['category']] ?? categories['other']!;
    final status = rowStatus(row, day, state.now);
    final title = reminder['title'] as String;
    final done = status == 'done', skipped = status == 'skipped';
    String note = '';
    if (row.snoozed && !done) {
      note = 'Snoozed to ${formatTime(row.time)}';
    } else if (row.moved) {
      note = 'Moved from ${formatDate(row.originalDay, 'short')}';
    } else if (row.originalDay != day) {
      note = 'From ${formatDate(row.originalDay, 'short')}';
    }
    final pet = showPet ? state.petById(reminder['petId'] as String?) : null;
    final canToggle = !after(day, state.today);
    final canSnooze = day == state.today && (status == 'upcoming' || status == 'overdue');
    final meta = sansStyle(13.4, color: p.ink2);
    final statusInfo = _statusText[status];

    final body = Container(
      padding: EdgeInsets.fromLTRB(tight ? 10 : 12, 8, 8, 8),
      decoration: done || skipped
          ? null
          : BoxDecoration(
              color: p.paper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: status == 'overdue' ? Color.lerp(p.line, p.overdue, .45)! : p.line),
            ),
      child: Row(children: [
        if (!narrow) ...[Tile(category.icon, tone: category.tone), SizedBox(width: tight ? 8 : 12)],
        Expanded(
          child: Semantics(
            button: true,
            label: '$title, ${formatTime(row.time)}${statusInfo != null ? ', ${statusInfo.$2}' : ''}',
            excludeSemantics: true, onTap: onOpen,
            child: InkWell(
              onTap: onOpen,
              borderRadius: BorderRadius.circular(10),
              hoverColor: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(title,
                        style: sansStyle(16, weight: FontWeight.w700, color: done || skipped ? p.ink2 : p.ink).copyWith(
                          decoration: done || skipped ? TextDecoration.lineThrough : null,
                          decorationColor: p.ink2.withValues(alpha: .5),
                        )),
                    Wrap(spacing: 12, runSpacing: 2, children: [
                      Text(category.label, style: meta),
                      if (pet != null) Text(pet['name'] as String, style: meta.copyWith(color: p.ink, fontWeight: FontWeight.w600)),
                      if (statusInfo != null) _StatusLabel(status: status, icon: statusInfo.$1, label: statusInfo.$2),
                      if (note.isNotEmpty) Text(note, style: meta),
                    ]),
                    if (str(reminder['notes']).isNotEmpty)
                      Text(reminder['notes'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: meta),
                  ]),
                ),
              ),
            ),
          ),
        ),
        if (canSnooze)
          IconBtn('snooze', quiet: true, label: 'Snooze $title 10 minutes', onPressed: () => state.snooze(row.id, row.originalDay, 10)),
        if (canToggle && !skipped) CheckBtn(checked: done, label: done ? 'Mark $title not done' : 'Mark $title done', onPressed: () => state.toggleTask(row.id, row.originalDay)),
      ]),
    );

    final timeCol = narrow ? 54.0 : 74.0;
    return Row(children: [
      SizedBox(
        width: timeCol,
        child: Text(formatTime(row.time), textAlign: TextAlign.right, softWrap: false, overflow: TextOverflow.visible, style: sansStyle(narrow ? 12.2 : 13.4, weight: FontWeight.w600, color: p.ink2)),
      ),
      SizedBox(width: narrow ? 8 : 11),
      SizedBox(
        width: narrow ? 22 : 26,
        child: Center(child: LeashNode(key: nodeKey, status: status, pop: done && state.justDone == row.key)),
      ),
      SizedBox(width: narrow ? 8 : 11),
      Expanded(
        child: SwipeToToggle(
          enabled: canToggle && !skipped,
          done: done,
          onToggle: () => state.toggleTask(row.id, row.originalDay),
          child: done || skipped ? CustomPaint(painter: DashedBorder(color: p.line, radius: 18, width: 1), child: body) : body,
        ),
      ),
    ]);
  }
}

/// Swipe a task to the right to tick it, or untick it when done. Let go early and it springs back.
/// The check button stays for keyboards and screen readers; this is a shortcut for touch.
class SwipeToToggle extends StatefulWidget {
  const SwipeToToggle({super.key, required this.child, required this.done, required this.onToggle, this.enabled = true});
  final Widget child;
  final bool done, enabled;
  final VoidCallback onToggle;
  @override
  State<SwipeToToggle> createState() => _SwipeToToggleState();
}

class _SwipeToToggleState extends State<SwipeToToggle> with SingleTickerProviderStateMixin {
  late final _x = AnimationController.unbounded(vsync: this);
  double _width = 1;
  bool _armed = false;

  double get _threshold => _width * .4;

  void _update(DragUpdateDetails details) {
    _x.stop();
    // Past the threshold the row resists, so the finger feels the commit point.
    final delta = details.primaryDelta! * (_x.value > _threshold ? .35 : 1);
    _x.value = (_x.value + delta).clamp(0, _width * .75);
    final armed = _x.value >= _threshold;
    if (armed != _armed) {
      setState(() => _armed = armed);
    }
  }

  void _end(DragEndDetails details) {
    final speed = details.primaryVelocity ?? 0;
    if (_armed || speed > 900 && _x.value > 24) widget.onToggle();
    setState(() => _armed = false);
    if (AppScope.maybeReduced(context)) {
      _x.value = 0;
    } else {
      _x.animateWith(SpringSimulation(Springs.expressiveDefaultSpatial, _x.value, 0, speed.clamp(-2000, 0).toDouble()));
    }
  }

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final p = context.pal;
    final (bg, fg) = widget.done ? (p.sand, p.ink) : (p.leash, p.onPine);
    return LayoutBuilder(builder: (context, box) {
      _width = box.maxWidth;
      return GestureDetector(
        onHorizontalDragUpdate: _update,
        onHorizontalDragEnd: _end,
        onHorizontalDragCancel: () => _end(DragEndDetails()),
        child: AnimatedBuilder(
          animation: _x,
          builder: (context, child) {
            final x = math.max(_x.value, 0.0);
            return Stack(children: [
              if (x > 0)
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: Opacity(
                      opacity: (x / _threshold).clamp(.25, 1),
                      child: Container(
                        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
                        padding: const EdgeInsets.only(left: 18),
                        alignment: Alignment.centerLeft,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          AnimatedScale(
                            scale: _armed ? 1.25 : 1,
                            duration: Motion.press,
                            curve: Motion.spring,
                            child: PawIcon(widget.done ? 'restore' : 'check', size: 22, stroke: 2.6, color: fg),
                          ),
                          const SizedBox(width: 8),
                          Text(widget.done ? 'Not done' : 'Done', style: sansStyle(15, weight: FontWeight.w700, color: fg)),
                        ]),
                      ),
                    ),
                  ),
                ),
              Transform.translate(offset: Offset(x, 0), child: child),
            ]);
          },
          child: widget.child,
        ),
      );
    });
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel({required this.status, required this.icon, required this.label});
  final String status, icon, label;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = status == 'overdue' ? p.overdue : status == 'done' ? p.forest : p.ink2;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      PawIcon(icon, size: 15, color: color),
      const SizedBox(width: 3),
      Text(label, style: sansStyle(13.4, weight: status == 'skipped' ? FontWeight.w400 : FontWeight.w600, color: color)),
    ]);
  }
}

/// The square tick box on a task.
class CheckBtn extends StatelessWidget {
  const CheckBtn({super.key, required this.checked, required this.label, required this.onPressed, this.compact = false, this.glyph});
  final bool checked, compact;
  final Widget? glyph;
  final String label;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      button: true,
      toggled: checked,
      label: label,
      excludeSemantics: true, onTap: onPressed,
      child: PressScale(
        child: InkResponse(
          onTap: onPressed,
          radius: 22,
          highlightShape: BoxShape.rectangle,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: AnimatedContainer(
                duration: Motion.micro,
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: checked ? compact ? p.mint : p.leash : p.paper,
                  border: Border.all(color: checked ? compact ? p.mint : p.leash : p.lineStrong, width: compact ? 1.5 : 2),
                  borderRadius: BorderRadius.circular(compact ? 99 : 9),
                ),
                alignment: Alignment.center,
                child: AnimatedScale(
                  scale: checked ? 1 : .6,
                  duration: Motion.press,
                  curve: Motion.spring,
                  child: AnimatedOpacity(opacity: checked ? 1 : 0, duration: Motion.micro, child: glyph ?? PawIcon('check', size: compact ? 14 : 16, stroke: compact ? 2 : 3, color: compact ? p.mintInk : p.onPine)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Today's and the calendar's timeline, grouped into parts of the day when [parts] is true.
class Timeline extends StatelessWidget {
  const Timeline({super.key, required this.rows, required this.day, required this.label, this.parts = false, this.showPet = false, required this.onOpen});
  final List<CareRow> rows;
  final String day, label;
  final bool parts, showPet;
  final void Function(CareRow row) onOpen;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final narrow = isNarrow(context);
    final entries = <LeashEntry>[];
    String? currentPart;
    for (final row in rows) {
      if (parts) {
        final part = row.time.compareTo('12:00') < 0 ? 'Morning' : row.time.compareTo('17:00') < 0 ? 'Afternoon' : 'Evening';
        if (part != currentPart) {
          currentPart = part;
          entries.add(LeashEntry(
            id: 'part-$part',
            node: false,
            builder: (_) => ExcludeSemantics(
              child: Padding(
                padding: EdgeInsets.only(left: (narrow ? 54 + 22 + 18 : 74 + 26 + 22).toDouble(), top: entries.isEmpty ? 0 : 10),
                child: Text(part, style: sansStyle(13.6, weight: FontWeight.w600, color: p.ink2)),
              ),
            ),
          ));
        }
      }
      final status = rowStatus(row, day, state.now);
      entries.add(LeashEntry(
        id: row.key,
        walked: status == 'done' || status == 'skipped',
        builder: (key) => TaskRow(row: row, day: day, nodeKey: key, showPet: showPet, onOpen: () => onOpen(row)),
      ));
    }
    return Semantics(label: label, container: true, explicitChildNodes: true, child: LeashColumn(entries: entries, fresh: state.justDone));
  }
}

// ---------- charts ----------

/// Progress ring for the Today hero. [value] from 0 to 1.
class Ring extends StatelessWidget {
  const Ring({super.key, required this.value, required this.label, this.size = 58, required this.track});
  final double value, size;
  final String label;
  final Color track;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final still = AppScope.maybeReduced(context);
    return Semantics(
      label: label,
      image: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? value : 0, end: value),
        duration: still ? Duration.zero : Motion.progress,
        curve: Motion.easeOut,
        builder: (context, v, _) => CustomPaint(size: Size.square(size), painter: _RingPainter(v, track, p.forest)),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.track, this.color);
  final double value;
  final Color track, color;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: 26 * s);
    canvas.drawCircle(rect.center, 26 * s, strokePaint(track, 7 * s));
    if (value > 0) canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * value, false, strokePaint(color, 7 * s));
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color;
}

/// Tiny decorative trend line. The numbers are in nearby text.
class Sparkline extends StatelessWidget {
  const Sparkline(this.points, {super.key});
  final List<WeightPoint> points;
  @override
  Widget build(BuildContext context) {
    if (points.length < 2) return const SizedBox();
    final color = context.pal.lilacInk;
    final still = AppScope.maybeReduced(context);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? 1 : 0, end: 1),
        duration: Motion.progress,
        curve: Motion.easeOut,
        builder: (context, t, _) => CustomPaint(size: const Size(120, 34), painter: _SparkPainter(points, color, t)),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.points, this.color, this.t);
  final List<WeightPoint> points;
  final Color color;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final values = points.map((pt) => pt.kg).toList();
    final min = values.reduce(math.min);
    final range = math.max(values.reduce(math.max) - min, .5);
    final span = math.max(diffDays(points.first.date, points.last.date), 1);
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = 3 + diffDays(points.first.date, points[i].date) / span * (size.width - 6);
      final y = 3 + (1 - (points[i].kg - min) / range) * (size.height - 6);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(partial(path, t), strokePaint(color, 2.2)..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.t != t || old.points != points;
}

/// Line chart of recorded weights only: no interpolation between missing days, no zero fill.
class WeightChart extends StatefulWidget {
  const WeightChart({super.key, required this.points, required this.unit, required this.title, this.onSelect, this.compact = false});
  final List<WeightPoint> points;
  final String unit, title;
  final ValueChanged<WeightPoint>? onSelect;
  final bool compact;
  @override
  State<WeightChart> createState() => _WeightChartState();
}

class _WeightChartState extends State<WeightChart> {
  int? _active;
  @override
  void didUpdateWidget(covariant WeightChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_active case final int index) {
      if (index >= widget.points.length || index >= oldWidget.points.length ||
          widget.points[index].id != oldWidget.points[index].id) {
        _active = null;
      }
    }
  }
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  String _label(WeightPoint point) => '${formatDate(point.date)}: ${formatWeight(point.kg, widget.unit)}';

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final points = widget.points;
    final still = AppScope.maybeReduced(context);
    final summary = '${widget.title}, ${points.length} measurement${points.length == 1 ? '' : 's'}: ${points.map(_label).join('; ')}';
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      final height = widget.compact ? (width * .37).clamp(114.0, 190.0) : width * 220 / 640;
      final geometry = _ChartGeometry(points, widget.unit, Size(width, height), widget.compact);
      int nearest(Offset at) {
        var best = 0;
        for (var i = 1; i < geometry.coords.length; i++) {
          final dx = (geometry.coords[i].dx - at.dx).abs();
          final previous = (geometry.coords[best].dx - at.dx).abs();
          if (dx < previous || (dx == previous &&
              (geometry.coords[i].dy - at.dy).abs() < (geometry.coords[best].dy - at.dy).abs())) { best = i; }
        }
        return best;
      }

      return Semantics(
        label: summary,
        focusable: true,
        child: Focus(
          focusNode: _focus,
          onFocusChange: (focused) => setState(() => _active = focused ? (_active ?? points.length - 1) : null),
          onKeyEvent: (node, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            final step = event.logicalKey == LogicalKeyboardKey.arrowRight ? 1 : event.logicalKey == LogicalKeyboardKey.arrowLeft ? -1 : 0;
            if (step == 0) return KeyEventResult.ignored;
            setState(() => _active = ((_active ?? points.length - 1) + step).clamp(0, points.length - 1));
            widget.onSelect?.call(points[_active!]);
            return KeyEventResult.handled;
          },
          child: MouseRegion(
            onHover: (event) => setState(() => _active = nearest(event.localPosition)),
            onExit: (_) => setState(() => _active = null),
            child: GestureDetector(
              onHorizontalDragStart: (details) => setState(() => _active = nearest(details.localPosition)),
              onHorizontalDragUpdate: (details) {
                final index = nearest(details.localPosition);
                if (index != _active) setState(() => _active = index);
              },
              onHorizontalDragEnd: (_) {
                if (_active case final int index) widget.onSelect?.call(points[index]);
              },
              onTapUp: (details) {
                setState(() => _active = nearest(details.localPosition));
                widget.onSelect?.call(points[_active!]);
              },
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: still ? 1 : 0, end: 1),
                duration: Motion.progress,
                curve: Motion.easeOut,
                builder: (context, t, _) => Stack(clipBehavior: Clip.none, children: [
                  CustomPaint(size: Size(width, height), painter: _ChartPainter(geometry, p, t, _active, _focus.hasFocus, widget.compact)),
                  if (_active != null && _active! < points.length)
                    Positioned(
                      left: (geometry.coords[_active!].dx).clamp(80, math.max(80, width - 80)) - 80,
                      top: geometry.coords[_active!].dy - 44,
                      width: 160,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(10)),
                          child: Text(_label(points[_active!]), softWrap: false, style: sansStyle(13.4, weight: FontWeight.w600, color: p.ground)),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _ChartGeometry {
  _ChartGeometry(this.points, this.unit, this.size, bool compact) {
    final sx = size.width / 640, sy = size.height / 220;
    final top = 18.0, right = compact ? 28.0 : 18.0, bottom = compact ? 60.0 : 30.0, left = compact ? 28.0 : 44.0;
    final values = points.map((pt) => toUnit(pt.kg, unit)).toList();
    var lo = values.reduce(math.min), hi = values.reduce(math.max);
    final spread = math.max(hi - lo, unit == 'lb' ? 2 : 1);
    if (!compact || lo == hi) {
      lo -= spread * .25;
      hi += spread * .25;
    }
    min = lo;
    max = hi;
    final first = points.first.date;
    final span = math.max(diffDays(first, points.last.date), 1);
    final sameDay = <String, int>{};
    for (var i = 0; i < points.length; i++) {
      final offset = sameDay[points[i].date] = (sameDay[points[i].date] ?? -1) + 1;
      final x = points.length == 1 ? left + (640 - left - right) / 2 : left + diffDays(first, points[i].date) / span * (640 - left - right) + offset * 6;
      final y = top + (1 - (values[i] - lo) / (hi - lo)) * (220 - top - bottom);
      coords.add(Offset(math.min(x, 640 - right) * sx, y * sy));
    }
    plot = Rect.fromLTRB(left * sx, top * sy, (640 - right) * sx, (220 - bottom) * sy);
  }
  final List<WeightPoint> points;
  final String unit;
  final Size size;
  final coords = <Offset>[];
  late final double min, max;
  late final Rect plot;
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.g, this.p, this.t, this.active, this.focused, this.compact);
  final _ChartGeometry g;
  final Palette p;
  final double t;
  final int? active;
  final bool focused, compact;
  Color get _ink => compact ? p.mintInk : p.lilacInk;

  void _text(Canvas canvas, String text, Offset at, TextAlign align) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: sansStyle(12, color: _ink.withValues(alpha: .8))),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = align == TextAlign.right ? at.dx - painter.width : at.dx;
    painter.paint(canvas, Offset(dx, at.dy - painter.height + 3));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = _ink.withValues(alpha: .14)
      ..strokeWidth = 1;
    for (final f in [0.0, .5, 1.0]) {
      final y = g.plot.top + f * g.plot.height;
      canvas.drawLine(Offset(g.plot.left, y), Offset(g.plot.right, y), grid);
      final value = g.min + (g.max - g.min) * (1 - f);
      if (!compact) _text(canvas, trimNumber(value), Offset(g.plot.left - 8, y + 4), TextAlign.right);
    }
    final dateY = size.height - 8;
    _text(canvas, formatDate(g.points.first.date, 'short'), Offset(g.plot.left, dateY), TextAlign.left);
    if (g.points.last.date != g.points.first.date) {
      _text(canvas, formatDate(g.points.last.date, 'short'), Offset(g.plot.right, dateY), TextAlign.right);
    }
    if (compact && g.points.length <= 4) {
      var previousX = g.plot.left + 19;
      for (var i = 1; i < g.points.length - 1; i++) {
        final x = g.coords[i].dx;
        if (x - previousX < 42 || g.plot.right - x < 61) continue;
        _text(canvas, formatDate(g.points[i].date, 'short'), Offset(x - 18, dateY), TextAlign.left);
        previousX = x;
      }
    }
    if (g.coords.length > 1) {
      final line = Path()..moveTo(g.coords.first.dx, g.coords.first.dy);
      for (final c in g.coords.skip(1)) {
        line.lineTo(c.dx, c.dy);
      }
      final area = Path.from(line)
        ..lineTo(g.coords.last.dx, g.plot.bottom)
        ..lineTo(g.coords.first.dx, g.plot.bottom)
        ..close();
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(g.plot.left, 0, g.plot.width * t, size.height));
      canvas.drawPath(area, Paint()..shader = LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [_ink.withValues(alpha: .2), _ink.withValues(alpha: .015)],
      ).createShader(g.plot));
      canvas.restore();
      canvas.drawPath(partial(line, t), strokePaint(_ink, 2.6)..strokeJoin = StrokeJoin.round);
    }
    for (var i = 0; i < g.coords.length; i++) {
      final on = i == active;
      if (on) {
        final point = g.coords[i];
        canvas.drawLine(Offset(point.dx, g.plot.top), Offset(point.dx, g.plot.bottom),
          Paint()..color = _ink.withValues(alpha: .45)..strokeWidth = 1.5);
        canvas.drawCircle(point, 13, Paint()..color = _ink.withValues(alpha: .16));
      }
      canvas.drawCircle(g.coords[i], 5, Paint()..color = on ? _ink : compact && i == g.coords.length - 1 ? const Color(0xFFBFF36C) : p.paper);
      canvas.drawCircle(g.coords[i], 5, strokePaint(_ink, on ? 6 : 2.5));
      if (on && focused) canvas.drawCircle(g.coords[i], 11, strokePaint(p.forest, 2));
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) => true;
}

/// Horizontal bars: (label, value, text).
class BarRows extends StatelessWidget {
  const BarRows(this.items, {super.key, this.tone = 'mint'});
  final List<(String, double, String)> items;
  final String tone;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final max = items.fold<double>(0, (m, item) => math.max(m, item.$2));
    if (max == 0) return const SizedBox();
    final color = tone == 'butter' ? Color.lerp(p.butter, p.butterInk, .7)! : p.forest;
    final still = AppScope.maybeReduced(context);
    final tight = screenWidth(context) <= 380;
    return Column(children: [
      for (final (label, value, text) in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(
            label: '$label: $text',
            excludeSemantics: true,
            child: Builder(builder: (context) {
              final bar = TweenAnimationBuilder<double>(
                tween: Tween(begin: still ? value / max : 0, end: value / max),
                duration: Motion.progress,
                curve: Motion.easeOut,
                builder: (context, f, _) => Container(
                  height: 10,
                  decoration: BoxDecoration(color: p.ink.withValues(alpha: .07), borderRadius: BorderRadius.circular(99)),
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: f,
                    child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99))),
                  ),
                ),
              );
              final labelText = Text(label, style: sansStyle(14.4));
              final valueText = Text(text, style: sansStyle(14.4, weight: FontWeight.w600));
              return tight
                  ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [Expanded(child: labelText), valueText]),
                      const Gap(4),
                      bar,
                    ])
                  : Row(children: [
                      SizedBox(width: 144, child: labelText),
                      const Gap(10),
                      Expanded(child: bar),
                      const Gap(10),
                      valueText,
                    ]);
            }),
          ),
        ),
    ]);
  }
}

// ---------- form fields ----------

/// A labelled field: label, optional marker, then the control.
class Field extends StatelessWidget {
  const Field({super.key, required this.label, required this.child, this.optional = false, this.color});
  final String label;
  final bool optional;
  final Widget child;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text.rich(TextSpan(children: [
        TextSpan(text: label, style: sansStyle(14.4, weight: FontWeight.w600, color: color ?? p.ink)),
        if (optional) TextSpan(text: '  optional', style: sansStyle(14.4, color: p.ink2)),
      ])),
      const Gap(6),
      child,
    ]);
  }
}

class Input extends StatelessWidget {
  const Input({super.key, required this.controller, required this.label, this.maxLength = 120, this.hint, this.lines = 1, this.number = false, this.autofocus = false, this.onChanged, this.onSubmitted, this.prefixIcon});
  final TextEditingController controller;
  final String label;
  final int maxLength, lines;
  final String? hint;
  final bool number, autofocus;
  final ValueChanged<String>? onChanged, onSubmitted;
  final String? prefixIcon;
  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        autofocus: autofocus,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 3,
        keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : lines > 1 ? TextInputType.multiline : TextInputType.text,
        inputFormatters: [LengthLimitingTextInputFormatter(maxLength)],
        style: sansStyle(16, weight: FontWeight.w400, color: context.pal.ink),
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        decoration: InputDecoration(
          hintText: hint,
          semanticCounterText: '',
          prefixIcon: prefixIcon == null ? null : Padding(padding: const EdgeInsets.only(left: 12, right: 8), child: PawIcon(prefixIcon!, color: context.pal.ink2)),
          prefixIconConstraints: const BoxConstraints(minWidth: 42),
        ),
      );
}

/// A drop-down list styled like the other inputs.
class Select<T> extends StatelessWidget {
  const Select({super.key, required this.value, required this.options, required this.onChanged, required this.label});
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  final String label;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      label: label,
      child: InputDecorator(
        decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 2)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: options.containsKey(value) ? value : options.keys.first,
            isExpanded: true,
            borderRadius: BorderRadius.circular(12),
            dropdownColor: p.paper,
            focusColor: Colors.transparent,
            icon: PawIcon('down', size: 18, color: p.ink2),
            style: sansStyle(16, color: p.ink),
            items: [for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
      ),
    );
  }
}

/// A button that shows a date and opens the date picker.
class DateInput extends StatelessWidget {
  const DateInput({super.key, required this.value, required this.onChanged, required this.label, this.first, this.last, this.optional = false});
  final String value;
  final ValueChanged<String> onChanged;
  final String label;
  final String? first, last;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final shown = isDateKey(value) ? formatDate(value) : 'Not set';
    Future<void> pick() async {
      final today = AppScope.read(context).today;
      final firstDate = localDate(first ?? '1990-01-01');
      final lastDate = localDate(last ?? addDays(today, 3650));
      var initial = localDate(isDateKey(value) ? value : (last != null && before(last!, today) ? last! : today));
      if (initial.isBefore(firstDate)) initial = firstDate;
      if (initial.isAfter(lastDate)) initial = lastDate;
      final picked = await showDatePicker(context: context, initialDate: initial, firstDate: firstDate, lastDate: lastDate, helpText: label);
      if (picked != null) onChanged(dateKey(picked));
    }

    return Semantics(
      button: true,
      label: '$label, $shown',
      excludeSemantics: true,
      onTap: pick,
      customSemanticsActions: optional && isDateKey(value) ? {CustomSemanticsAction(label: 'Clear $label'): () => onChanged('')} : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: pick,
        child: InputDecorator(
          decoration: InputDecoration(
            suffixIcon: optional && isDateKey(value)
                ? IconButton(tooltip: 'Clear $label', onPressed: () => onChanged(''), icon: PawIcon('close', size: 18, color: p.ink2))
                : Padding(padding: const EdgeInsets.only(right: 10), child: PawIcon('calendar', size: 20, color: p.ink2)),
            suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          ),
          child: Text(shown, style: sansStyle(16, color: isDateKey(value) ? p.ink : p.ink2)),
        ),
      ),
    );
  }
}

/// A button that shows a time and opens the time picker.
class TimeInput extends StatelessWidget {
  const TimeInput({super.key, required this.value, required this.onChanged, required this.label});
  final String value;
  final ValueChanged<String> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Future<void> pick() async {
      final parts = value.split(':').map(int.parse).toList();
      final picked = await showTimePicker(
        context: context,
        helpText: label,
        initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: prefs.clock == '24'), child: child!),
      );
      if (picked != null) onChanged('${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}');
    }

    return Semantics(
      button: true,
      label: '$label, ${formatTime(value)}',
      excludeSemantics: true,
      onTap: pick,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: pick,
        child: InputDecorator(
          decoration: InputDecoration(
            suffixIcon: Padding(padding: const EdgeInsets.only(right: 10), child: PawIcon('clock', size: 20, color: p.ink2)),
            suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          ),
          child: Text(formatTime(value), style: sansStyle(16, color: p.ink)),
        ),
      ),
    );
  }
}

/// A checkbox with its label, the whole row clickable.
class CheckRow extends StatelessWidget {
  const CheckRow({super.key, required this.value, required this.label, required this.onChanged, this.child});
  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;
  final Widget? child;
  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: InkWell(
          onTap: () => onChanged(!value),
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(children: [
              Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
              const Gap(6),
              Expanded(child: child ?? Text(label, style: sansStyle(14.7))),
            ]),
          ),
        ),
      );
}

/// Pill-shaped choices, one selected: theme, motion, reminder scope.
class Choices<T> extends StatelessWidget {
  const Choices({super.key, required this.options, required this.value, required this.onChanged, required this.label, this.vertical = false});
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;
  final String label;
  final bool vertical;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget pill(T key, String text) {
      final on = key == value;
      return Semantics(
        inMutuallyExclusiveGroup: true,
        checked: on,
        button: true,
        label: text,
        excludeSemantics: true, onTap: () => onChanged(key),
        child: InkWell(
          onTap: () => onChanged(key),
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: Motion.micro,
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
            decoration: BoxDecoration(
              color: on ? p.mint : p.paper,
              border: Border.all(color: on ? p.forest : p.line),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(mainAxisSize: vertical ? MainAxisSize.max : MainAxisSize.min, children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? p.forest : p.lineStrong, width: on ? 6 : 2), color: p.paper),
              ),
              const Gap(8),
              Flexible(child: Text(text, style: sansStyle(14.7, weight: FontWeight.w600, color: on ? p.mintInk : p.ink))),
            ]),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(header: true, child: Text(label, style: sansStyle(14.4, weight: FontWeight.w600))),
      const Gap(8),
      vertical
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final e in options.entries) Padding(padding: const EdgeInsets.only(bottom: 6), child: pill(e.key, e.value)),
            ])
          : Wrap(spacing: 8, runSpacing: 8, children: [for (final e in options.entries) pill(e.key, e.value)]),
    ]);
  }
}

String plural2(int n, String one, String many) => '$n ${n == 1 ? one : many}';
