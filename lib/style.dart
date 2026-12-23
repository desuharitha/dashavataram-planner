import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'data.dart';

const Color maroon = Color(0xFF4A0F10);
const Color gold = Color(0xFFE8C766);
const Color cream = Color(0xFFFCF3E1);
const Color ink = Color(0xFF3A2320);

const List<String> weekdays = <String>[
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
];

TextStyle title(double size, Color color) => GoogleFonts.cinzel(
    fontSize: size, color: color, fontWeight: FontWeight.w700, height: 1.25);
TextStyle verse(double size, Color color) => GoogleFonts.playfairDisplay(
    fontSize: size, color: color, fontStyle: FontStyle.italic, height: 1.35);
TextStyle body(double size, Color color) => GoogleFonts.ebGaramond(
    fontSize: size, color: color, fontWeight: FontWeight.w500, height: 1.45);

/// The planner page: month colour, muggu chain border, gold-edged cream card.
class MugguPage extends StatelessWidget {
  const MugguPage({super.key, required this.color, required this.child});
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color,
      child: SafeArea(
        child: CustomPaint(
          painter: _ChainBorder(),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: cream,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: gold, width: 1.5),
              ),
              child: Material(
                color: Colors.transparent,
                // Phones have a back gesture; browsers need a button.
                child: !kIsWeb
                    ? child
                    : Column(children: <Widget>[
                        const Align(
                            alignment: Alignment.centerLeft,
                            child: BackButton(color: maroon)),
                        Expanded(child: child),
                      ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChainBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.white.withAlpha(215)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final dot = Paint()..color = Colors.white.withAlpha(215);
    const inset = 10.0;
    void side(Offset a, Offset b) {
      final v = b - a;
      final n = math.max(2, (v.distance / 14).round());
      final u = v / v.distance;
      final normal = Offset(-u.dy, u.dx);
      for (final sign in <double>[1, -1]) {
        final path = Path()..moveTo(a.dx, a.dy);
        final steps = n * 8;
        for (var i = 1; i <= steps; i++) {
          final p = a +
              v * (i / steps) +
              normal * (sign * 4.5 * math.sin(math.pi * i / 8));
          path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(path, line);
      }
      for (var i = 0; i < n; i++) {
        canvas.drawCircle(a + v * ((i + .5) / n), 1.4, dot);
      }
    }

    final r = Rect.fromLTRB(
        inset, inset, size.width - inset, size.height - inset);
    if (r.width <= 0 || r.height <= 0) return;
    side(r.topLeft, r.topRight);
    side(r.topRight, r.bottomRight);
    side(r.bottomRight, r.bottomLeft);
    side(r.bottomLeft, r.topLeft);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Eight interlocking kolam loops, one per habit. Each draws itself when done.
class HabitMuggu extends StatelessWidget {
  const HabitMuggu({super.key, required this.done, required this.color});
  final List<bool> done;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final complete = done.every((d) => d);
    return Semantics(
      label: '${done.where((d) => d).length} of 8 habits complete',
      child: SizedBox(
        width: 190,
        height: 190,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            AnimatedOpacity(
              opacity: complete ? 1 : 0,
              duration: const Duration(milliseconds: 900),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                      colors: <Color>[gold.withAlpha(170), gold.withAlpha(0)]),
                ),
              ),
            ),
            for (var i = 0; i < 8; i++)
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: done[i] ? 1 : 0),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeInOut,
                builder: (context, t, _) =>
                    CustomPaint(painter: _LoopPainter(i, t, color)),
              ),
          ],
        ),
      ),
    );
  }
}

class _LoopPainter extends CustomPainter {
  _LoopPainter(this.index, this.t, this.color);
  final int index;
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(index * math.pi / 4);
    final r = size.shortestSide / 2 - 6;
    // Wide petals overlap their neighbours, giving the woven kolam look.
    final loop = Path()
      ..moveTo(0, 0)
      ..cubicTo(r * .75, -r * .35, r * .55, -r, 0, -r)
      ..cubicTo(-r * .55, -r, -r * .75, -r * .35, 0, 0);
    canvas.drawPath(
        loop,
        Paint()
          ..color = color.withAlpha(38)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    canvas.drawCircle(
        Offset(0, -r * .72), 2.6, Paint()..color = color.withAlpha(150));
    if (t <= 0) return;
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;
    for (final m in loop.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * t), pen);
    }
  }

  @override
  bool shouldRepaint(_LoopPainter old) => old.t != t || old.color != color;
}

/// Temple tower with a tier per month and a lamp per day.
class Gopuram extends StatelessWidget {
  const Gopuram(
      {super.key,
      required this.lamps,
      required this.today,
      required this.onMonth});
  final List<bool> lamps;
  final int today;
  final ValueChanged<int> onMonth;

  static const double _top = .10; // height share kept for the kalasams

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: .86,
      child: LayoutBuilder(builder: (context, box) {
        final h = box.maxHeight;
        return Semantics(
          label: '${lamps.where((l) => l).length} of 365 lamps lit',
          child: GestureDetector(
            onTapUp: (d) {
              final y = (d.localPosition.dy / h - _top) / (1 - _top);
              if (y < 0) return;
              onMonth(12 - (y * 12).floor().clamp(0, 11).toInt());
            },
            child: CustomPaint(
                size: Size.infinite, painter: _GopuramPainter(lamps, today)),
          ),
        );
      }),
    );
  }
}

class _GopuramPainter extends CustomPainter {
  _GopuramPainter(this.lamps, this.today);
  final List<bool> lamps;
  final int today;

  @override
  void paint(Canvas canvas, Size size) {
    final top = size.height * Gopuram._top;
    final tier = (size.height - top) / 12;
    final cx = size.width / 2;
    final edge = Paint()
      ..color = gold.withAlpha(150)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final wall = Paint()..color = Colors.black.withAlpha(45);
    final unlit = Paint()
      ..color = Colors.white.withAlpha(75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final glow = Paint()
      ..color = const Color(0xFFFFA726).withAlpha(130)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final flame = Paint()..color = const Color(0xFFFFE082);

    var index = 0;
    for (var m = 1; m <= 12; m++) {
      final y = size.height - tier * m; // January is the base
      final w = size.width * (.98 - .5 * (m - 1) / 11);
      final rect = Rect.fromLTWH(cx - w / 2, y + 1.5, w, tier - 3);
      final rr = RRect.fromRectAndRadius(rect, const Radius.circular(4));
      canvas.drawRRect(rr, wall);
      canvas.drawRRect(rr, edge);
      final n = Planner.daysIn(m);
      const cols = 11;
      final dx = w / (cols + .6), dy = (tier - 5) / 3;
      final radius = math.min(dx, dy) * .27;
      for (var d = 0; d < n; d++, index++) {
        final c = Offset(rect.left + dx * (d % cols + .8),
            rect.top + 1 + dy * (d ~/ cols + .5));
        if (lamps[index]) {
          canvas.drawCircle(c, radius * 2.1, glow);
          canvas.drawCircle(c, radius, flame);
        } else {
          canvas.drawCircle(c, radius, unlit);
        }
        if (index == today) {
          canvas.drawCircle(
              c,
              radius * 1.9,
              Paint()
                ..color = gold
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.6);
        }
      }
    }
    // Kalasams along the roof.
    final roof = size.width * .48;
    final pot = Paint()..color = gold;
    for (var i = 0; i < 7; i++) {
      final x = cx - roof / 2 + roof * (i + .5) / 7;
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(x, top - 7), width: 11, height: 10),
          pot);
      canvas.drawPath(
          Path()
            ..moveTo(x - 3, top - 11)
            ..lineTo(x, top - 25)
            ..lineTo(x + 3, top - 11)
            ..close(),
          pot);
    }
  }

  @override
  bool shouldRepaint(_GopuramPainter old) => true;
}
