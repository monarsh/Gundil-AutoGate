import 'package:flutter/widgets.dart';

/// Gate symbols drawn like the labels on the gate remote.
/// Button A: double gate (both leaves). Button B: single gate (one leaf).
class GateIcon extends StatelessWidget {
  const GateIcon({
    super.key,
    required this.isDouble,
    this.width = 120,
    this.color = const Color(0xFFFFFFFF),
  });

  final bool isDouble;
  final double width;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(width, width * 0.6),
    painter: _GatePainter(isDouble: isDouble, color: color),
  );
}

class _GatePainter extends CustomPainter {
  _GatePainter({required this.isDouble, required this.color});

  final bool isDouble;
  final Color color;

  // Virtual canvas: 200 x 120.
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 200, size.height / 120);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    // Posts with round caps.
    for (final x in [10.0, 178.0]) {
      canvas.drawRect(Rect.fromLTRB(x, 30, x + 12, 116), p);
      canvas.drawCircle(Offset(x + 6, 20), 9, p);
    }

    if (isDouble) {
      _leaf(canvas, p, 24, 52, 98, 110);
      _leaf(canvas, p, 102, 52, 176, 110);
      // Double arrow: the gate moves.
      canvas.drawLine(const Offset(70, 22), const Offset(130, 22), p);
      final head = Path()
        ..moveTo(78, 15)
        ..lineTo(70, 22)
        ..lineTo(78, 29)
        ..moveTo(122, 15)
        ..lineTo(130, 22)
        ..lineTo(122, 29);
      canvas.drawPath(head, p);
    } else {
      // Open leaf, swung towards the viewer.
      const top0 = Offset(26, 50), top1 = Offset(86, 30);
      const bot0 = Offset(26, 112), bot1 = Offset(86, 94);
      canvas.drawPath(
        Path()
          ..moveTo(top0.dx, top0.dy)
          ..lineTo(top1.dx, top1.dy)
          ..lineTo(bot1.dx, bot1.dy)
          ..lineTo(bot0.dx, bot0.dy)
          ..close(),
        p,
      );
      for (var i = 1; i < 4; i++) {
        final t = i / 4;
        canvas.drawLine(
          Offset.lerp(top0, top1, t)!,
          Offset.lerp(bot0, bot1, t)!,
          p,
        );
      }
      // Closed leaf.
      _leaf(canvas, p, 102, 52, 174, 110);
    }
  }

  void _leaf(Canvas c, Paint p, double l, double t, double r, double b) {
    c.drawRect(Rect.fromLTRB(l, t, r, b), p);
    for (var i = 1; i < 5; i++) {
      final x = l + (r - l) * i / 5;
      c.drawLine(Offset(x, t), Offset(x, b), p);
    }
  }

  @override
  bool shouldRepaint(_GatePainter old) =>
      old.isDouble != isDouble || old.color != color;
}
