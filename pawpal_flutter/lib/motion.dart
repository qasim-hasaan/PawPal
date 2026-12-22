// Small motion pieces: loading shimmer, drawn check, spring pop, count-up and a paw-print trail.
// Each one is still when the person prefers reduced motion.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'state.dart';
import 'theme.dart';

bool _still(BuildContext context) => AppScope.maybeReduced(context);

/// A placeholder block that shimmers while content loads; the layout does not move when it arrives.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, this.radius = 0});
  final double radius;
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final base = p.sand, light = Color.lerp(p.sand, p.paper, .7)!;
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(-1.6 + 3.2 * _c.value, -.3),
              end: Alignment(-.6 + 3.2 * _c.value, .3),
              colors: [base, light, base],
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// A circle and a check mark drawn in, for "saved", "booked" and "done" moments.
class DrawnCheck extends StatefulWidget {
  const DrawnCheck({super.key, this.size = 72, this.color, this.label});
  final double size;
  final Color? color;
  final String? label;
  @override
  State<DrawnCheck> createState() => _DrawnCheckState();
}

class _DrawnCheckState extends State<DrawnCheck> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Motion.celebrate);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still(context)) {
      _c.value = 1;
    } else if (_c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.pal.forest;
    return Semantics(
      label: widget.label,
      image: widget.label != null,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final t = _c.value;
          final scale = 1 + .08 * math.sin(math.pi * ((t - .6) / .4).clamp(0, 1));
          return Transform.scale(
            scale: scale,
            child: CustomPaint(size: Size.square(widget.size), painter: _CheckPainter(t, color, context.pal.ground)),
          );
        },
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.t, this.color, this.ground);
  final double t;
  final Color color, ground;
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final center = Offset(r, r);
    final ring = Curves.easeOut.transform((t / .55).clamp(0, 1));
    final fill = Curves.easeOut.transform(((t - .35) / .3).clamp(0, 1));
    final tick = Curves.easeOut.transform(((t - .5) / .4).clamp(0, 1));
    canvas.drawCircle(center, r * (.86 + .14 * fill), Paint()..color = color.withValues(alpha: .16 * fill));
    canvas.drawArc(Rect.fromCircle(center: center, radius: r * .78), -math.pi / 2, 2 * math.pi * ring, false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .1
          ..strokeCap = StrokeCap.round);
    final check = Path()
      ..moveTo(r * .58, r * 1.02)
      ..lineTo(r * .88, r * 1.3)
      ..lineTo(r * 1.44, r * .72);
    final metric = check.computeMetrics().first;
    canvas.drawPath(metric.extractPath(0, metric.length * tick),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .14
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t || old.color != color;
}

/// Springs a little when [active] turns on: saved bookmarks, favourites.
class Pop extends StatefulWidget {
  const Pop({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;
  @override
  State<Pop> createState() => _PopState();
}

class _PopState extends State<Pop> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Motion.celebrate);

  @override
  void didUpdateWidget(Pop old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active && !_still(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final t = _c.value;
          final scale = t == 0 ? 1.0 : 1 + .35 * math.sin(math.pi * t) * (1 - t);
          return Transform.scale(scale: scale, child: child);
        },
        child: widget.child,
      );
}

/// A number that counts up to [value] when it first shows or changes.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, required this.style, this.format});
  final num value;
  final TextStyle style;
  final String Function(num)? format;
  @override
  Widget build(BuildContext context) {
    final text = format?.call(value) ?? '${value.round()}';
    if (_still(context)) return Text(text, style: style);
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: Motion.progress,
        curve: Motion.easeOut,
        builder: (_, v, _) => Text(format?.call(v) ?? '${v.round()}', style: style),
      ),
    );
  }
}

/// Paw prints that appear one after another along a gentle arc: the all-done and booked celebration.
class PawTrail extends StatefulWidget {
  const PawTrail({super.key, this.count = 6, this.height = 48, this.color});
  final int count;
  final double height;
  final Color? color;
  @override
  State<PawTrail> createState() => _PawTrailState();
}

class _PawTrailState extends State<PawTrail> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still(context)) {
      _c.value = 1;
    } else if (_c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.pal.forest;
    return ExcludeSemantics(
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(builder: (context, box) {
          final step = box.maxWidth / (widget.count + 1);
          return AnimatedBuilder(
            animation: _c,
            builder: (_, _) => Stack(children: [
              for (var i = 0; i < widget.count; i++)
                () {
                  final start = i / (widget.count + 2);
                  final t = ((_c.value - start) / .25).clamp(0.0, 1.0);
                  final x = step * (i + .6);
                  final y = widget.height * .55 - math.sin(math.pi * (i + 1) / (widget.count + 1)) * widget.height * .35 + (i.isEven ? -5 : 5);
                  return Positioned(
                    left: x,
                    top: y - 9,
                    child: Opacity(
                      opacity: t,
                      child: Transform.rotate(angle: .5 + (i.isEven ? -.25 : .25), child: Transform.scale(scale: .6 + .4 * t, child: PawIcon('paw', size: 18, color: color))),
                    ),
                  );
                }(),
            ]),
          );
        }),
      ),
    );
  }
}

/// Three hearts that float up and fade each time [trigger] changes: patting the pet.
/// With reduced motion they simply show for a moment, without moving.
class Hearts extends StatefulWidget {
  const Hearts({super.key, required this.trigger, this.size = 22});
  final int trigger;
  final double size;
  @override
  State<Hearts> createState() => _HeartsState();
}

class _HeartsState extends State<Hearts> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didUpdateWidget(Hearts old) {
    super.didUpdateWidget(old);
    if (widget.trigger != old.trigger) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = _still(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            if (!_c.isAnimating) return const SizedBox.expand();
            return LayoutBuilder(builder: (context, box) {
              return Stack(children: [
                for (final (i, x) in const [.3, .5, .7].indexed)
                  () {
                    final t = still ? .4 : ((_c.value - i * .12) / .7).clamp(0.0, 1.0);
                    final opacity = still ? 1.0 : (t < .2 ? t / .2 : 1 - (t - .2) / .8);
                    return Positioned(
                      left: box.maxWidth * x - widget.size / 2 + (still ? 0 : math.sin(t * math.pi * 2 + i) * 6),
                      top: box.maxHeight * (.42 - .32 * t),
                      child: Opacity(
                        opacity: opacity.clamp(0, 1),
                        child: Transform.scale(
                          scale: still ? 1 : .6 + .5 * Curves.easeOutBack.transform(math.min(t * 2, 1)),
                          child: CustomPaint(size: Size.square(widget.size * (i == 1 ? 1.25 : 1)), painter: _HeartPainter(const Color(0xFFE0607A))),
                        ),
                      ),
                    );
                  }(),
              ]);
            });
          },
        ),
      ),
    );
  }
}

class _HeartPainter extends CustomPainter {
  _HeartPainter(this.color);
  final Color color;
  static final _path = _parse();

  // The heart icon's outline, built once in a 24 by 24 box.
  static Path _parse() => Path()
    ..moveTo(12, 20.5)
    ..cubicTo(12, 20.5, 4.5, 16.1, 4.5, 10.3)
    ..cubicTo(4.5, 6.4, 9.4, 4.6, 12, 7.6)
    ..cubicTo(14.6, 4.6, 19.5, 6.4, 19.5, 10.3)
    ..cubicTo(19.5, 16.1, 12, 20.5, 12, 20.5)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(_path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HeartPainter old) => old.color != color;
}

/// Fades a list item in, rising a few pixels, once when it first shows. Items after the sixth arrive together.
class Rise extends StatelessWidget {
  const Rise({super.key, required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (_still(context)) return child;
    final delay = math.min(index, 6) * .07;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: (320 / (1 - delay)).round()),
      builder: (_, v, child) {
        final t = Motion.easeOut.transform(((v - delay) / (1 - delay)).clamp(0.0, 1.0));
        return Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child));
      },
      child: child,
    );
  }
}

/// Animates its size as content appears or goes. With reduced motion it simply changes,
/// since AnimatedSize with a zero duration re-lays itself out during layout.
class Grow extends StatelessWidget {
  const Grow({super.key, required this.child, this.alignment = Alignment.topCenter});
  final Widget child;
  final AlignmentGeometry alignment;
  @override
  Widget build(BuildContext context) =>
      _still(context) ? child : AnimatedSize(duration: Motion.content, curve: Motion.easeOut, alignment: alignment, child: child);
}
