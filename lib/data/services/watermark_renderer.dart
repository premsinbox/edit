import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/entities/project.dart';

void paintWatermark(Canvas canvas, Rect area, LayerModel l, double scale) {
  final painter = TextPainter(
    text: TextSpan(
      text: l.text,
      style: TextStyle(
        fontFamily: l.font,
        fontSize: l.size * scale,
        fontWeight: FontWeight.w600,
        color: Color(l.color),
        letterSpacing: 1.5 * scale,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  if (l.text.isEmpty) {
    painter.dispose();
    return;
  }
  canvas.save();
  canvas.clipRect(area, doAntiAlias: true);
  if (l.pattern == 'single') {
    painter.paint(
      canvas,
      area.center - Offset(painter.width / 2, painter.height / 2),
    );
  } else {
    final factor = switch (l.pattern) {
      'sparse' => 2.8,
      'dense' => 1.35,
      _ => 1.9,
    };
    final dx = math.max(70 * scale, painter.width * factor),
        dy = math.max(60 * scale, painter.height * factor * 2);
    var row = 0;
    for (var y = area.top - dy; y < area.bottom + dy; y += dy, row++) {
      for (
        var x = area.left - dx + (row.isOdd ? dx / 2 : 0);
        x < area.right + dx;
        x += dx
      ) {
        painter.paint(canvas, Offset(x, y));
      }
    }
  }
  canvas.restore();
  painter.dispose();
}
