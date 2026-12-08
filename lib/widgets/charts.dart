import 'dart:math';

import 'package:flutter/material.dart';

/// Line chart with y gridlines and optional x labels. Plain CustomPainter so
/// there is no charting dependency to keep up to date.
class LineChart extends StatelessWidget {
  const LineChart(
      {super.key,
      required this.values,
      this.labels = const [],
      this.height = 200,
      this.minimal = false});

  final List<double> values;
  final List<String> labels;
  final double height;

  /// Sparkline mode: no axes, no labels.
  final bool minimal;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _LinePainter(
          values: values,
          labels: labels,
          minimal: minimal,
          line: cs.primary,
          grid: Theme.of(context).dividerColor,
          text: Theme.of(context).hintColor,
          fill: cs.surface,
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.values,
    required this.labels,
    required this.minimal,
    required this.line,
    required this.grid,
    required this.text,
    required this.fill,
  });

  final List<double> values;
  final List<String> labels;
  final bool minimal;
  final Color line, grid, text, fill;

  void _text(Canvas c, String s, Offset at, {TextAlign align = TextAlign.left}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(color: text, fontSize: 11)),
      textDirection: TextDirection.ltr,
    )..layout();
    var dx = at.dx;
    if (align == TextAlign.center) dx -= tp.width / 2;
    if (align == TextAlign.right) dx -= tp.width;
    tp.paint(c, Offset(dx, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    var lo = values.reduce(min), hi = values.reduce(max);
    if (hi - lo < 5) {
      lo -= 2.5;
      hi += 2.5;
    }
    final l = minimal ? 2.0 : 36.0, r = minimal ? 2.0 : 10.0;
    final t = minimal ? 4.0 : 10.0, b = minimal ? 4.0 : 22.0;
    final w = size.width - l - r, h = size.height - t - b;
    double x(int i) => l + (values.length > 1 ? i / (values.length - 1) : 0.5) * w;
    double y(double v) => t + (1 - (v - lo) / (hi - lo)) * h;

    if (!minimal) {
      final gp = Paint()..color = grid;
      for (var i = 0; i <= 3; i++) {
        final v = lo + (hi - lo) * i / 3;
        canvas.drawLine(Offset(l, y(v)), Offset(size.width - r, y(v)), gp);
        _text(canvas, v.round().toString(), Offset(l - 6, y(v)), align: TextAlign.right);
      }
      if (labels.length == values.length) {
        final step = max(1, (values.length / (size.width < 400 ? 3 : 6)).ceil());
        for (var i = 0; i < labels.length; i++) {
          if (i % step != 0 && i != labels.length - 1) continue;
          final align = values.length > 1 && i == labels.length - 1
              ? TextAlign.right
              : (i == 0 && values.length > 1 ? TextAlign.left : TextAlign.center);
          _text(canvas, labels[i], Offset(x(i), size.height - 8), align: align);
        }
      }
    }

    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final p = Offset(x(i), y(values[i]));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = minimal ? 2.5 : 3
          ..strokeJoin = StrokeJoin.round);
    if (!minimal) {
      for (var i = 0; i < values.length; i++) {
        final p = Offset(x(i), y(values[i]));
        canvas.drawCircle(p, 4, Paint()..color = fill);
        canvas.drawCircle(
            p,
            4,
            Paint()
              ..color = line
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter o) =>
      o.values != values || o.line != line || o.labels != labels;
}

/// Simple bar chart for daily steps with a goal line.
class StepBars extends StatelessWidget {
  const StepBars({super.key, required this.values, required this.goal, this.height = 140});
  final List<int> values;
  final int goal;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _BarPainter(values, goal, cs.primary, const Color(0xFF0F8F79),
            const Color(0xFFFF5A36), Theme.of(context).dividerColor),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.values, this.goal, this.bar, this.hit, this.goalColor, this.empty);
  final List<int> values;
  final int goal;
  final Color bar, hit, goalColor, empty;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final top = max(goal, values.fold<int>(0, max)).toDouble() * 1.1;
    if (top <= 0) return;
    const gap = 2.0;
    final bw = (size.width - gap * (values.length - 1)) / values.length;
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      final h = v <= 0 ? 2.0 : size.height * v / top;
      final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(i * (bw + gap), size.height - h, bw, h), const Radius.circular(3));
      canvas.drawRRect(r, Paint()..color = v <= 0 ? empty : (v >= goal ? hit : bar));
    }
    if (goal > 0) {
      final gy = size.height - size.height * goal / top;
      final p = Paint()
        ..color = goalColor
        ..strokeWidth = 1.5;
      for (var x = 0.0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, gy), Offset(min(x + 4, size.width), gy), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter o) => o.values != values || o.goal != goal;
}
