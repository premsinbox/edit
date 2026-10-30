import 'dart:math' as math;
import 'package:flutter/material.dart';

const shapeNames = {
  'rectangle': 'Rectangle',
  'rounded': 'Rounded rectangle',
  'circle': 'Circle',
  'line': 'Line',
  'arrow': 'Arrow',
  'triangle': 'Triangle',
  'diamond': 'Diamond',
  'star': 'Star',
  'heart': 'Heart',
};

void paintShape(
  Canvas canvas,
  Rect rect,
  String shape,
  Color color,
  double stroke,
) {
  final paint =
      Paint()
        ..color = color
        ..isAntiAlias = true;
  final w = rect.width, h = rect.height;
  canvas.save();
  canvas.translate(rect.left, rect.top);
  final bounds = Rect.fromLTWH(0, 0, w, h);
  switch (shape) {
    case 'circle':
      canvas.drawOval(bounds, paint);
    case 'rounded':
      canvas.drawRRect(
        RRect.fromRectAndRadius(bounds, Radius.circular(math.min(w, h) * .2)),
        paint,
      );
    case 'line':
      canvas.drawLine(
        Offset(0, h / 2),
        Offset(w, h / 2),
        paint
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    case 'arrow':
      final path =
          Path()
            ..moveTo(0, h * .35)
            ..lineTo(w * .65, h * .35)
            ..lineTo(w * .65, 0)
            ..lineTo(w, h / 2)
            ..lineTo(w * .65, h)
            ..lineTo(w * .65, h * .65)
            ..lineTo(0, h * .65)
            ..close();
      canvas.drawPath(path, paint);
    case 'triangle':
      canvas.drawPath(
        Path()
          ..moveTo(w / 2, 0)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        paint,
      );
    case 'diamond':
      canvas.drawPath(
        Path()
          ..moveTo(w / 2, 0)
          ..lineTo(w, h / 2)
          ..lineTo(w / 2, h)
          ..lineTo(0, h / 2)
          ..close(),
        paint,
      );
    case 'star':
      final path = Path();
      for (var i = 0; i < 10; i++) {
        final a = -math.pi / 2 + i * math.pi / 5, r = i.isEven ? .5 : .22;
        final point = Offset(
          w / 2 + w * r * math.cos(a),
          h / 2 + h * r * math.sin(a),
        );
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(path..close(), paint);
    case 'heart':
      canvas.drawPath(
        Path()
          ..moveTo(w / 2, h)
          ..cubicTo(-w * .25, h * .45, 0, -h * .2, w / 2, h * .22)
          ..cubicTo(w, -h * .2, w * 1.25, h * .45, w / 2, h)
          ..close(),
        paint,
      );
    default:
      canvas.drawRect(bounds, paint);
  }
  canvas.restore();
}

class ShapePreview extends CustomPainter {
  const ShapePreview(this.shape, this.color);
  final String shape;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) =>
      paintShape(canvas, Offset.zero & size, shape, color, 2);
  @override
  bool shouldRepaint(ShapePreview old) =>
      old.shape != shape || old.color != color;
}
