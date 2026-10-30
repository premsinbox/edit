import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/entities/project.dart';
import 'variables.dart';

class CanvasTextLayout {
  static String content(
    LayerModel layer,
    Project p,
    Recipient? row,
    int index,
  ) {
    final value = Variables.resolve(
      layer.text,
      row?.cells ?? {},
      index,
      p.name,
    );
    return switch (layer.textCase) {
      'upper' => value.toUpperCase(),
      'lower' => value.toLowerCase(),
      'title' => value
          .split(' ')
          .map(
            (s) =>
                s.isEmpty
                    ? s
                    : s[0].toUpperCase() + s.substring(1).toLowerCase(),
          )
          .join(' '),
      _ => value,
    };
  }

  static TextStyle style(LayerModel l, double scale, {double? size}) =>
      TextStyle(
        fontFamily: l.font,
        fontFamilyFallback: const [
          'Noto Sans Tamil',
          'Noto Sans Devanagari',
          'Noto Sans Telugu',
        ],
        fontSize: (size ?? l.size) * scale,
        color: Color(l.color),
        fontWeight: l.bold ? FontWeight.w700 : FontWeight.w400,
        fontStyle: l.italic ? FontStyle.italic : FontStyle.normal,
        decoration: TextDecoration.combine([
          if (l.underline) TextDecoration.underline,
          if (l.strike) TextDecoration.lineThrough,
        ]),
        letterSpacing: l.spacing * scale,
        wordSpacing: l.wordSpacing * scale,
        height: l.lineHeight,
        shadows:
            l.shadow
                ? [
                  Shadow(
                    color: Colors.black38,
                    offset: Offset(l.size * scale * .05, l.size * scale * .05),
                    blurRadius: l.size * scale * .1,
                  ),
                ]
                : null,
      );
  static LayerModel fit(
    LayerModel original,
    Project p,
    Recipient? row,
    int index,
  ) {
    if (original.type != 'text' || !original.tightText) return original.copy();
    final l = original.copy();
    final text = content(l, p, row, index);
    final maxWidth = 1200 * .9, maxHeight = 1200 / p.ratio * .8;
    TextPainter measure(double size, {double width = double.infinity}) =>
        TextPainter(
          text: TextSpan(
            text: text.isEmpty ? ' ' : text,
            style: style(l, 1, size: size),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: width);
    var size = l.size.clamp(1.0, 1000.0);
    var painter = measure(size);
    for (
      var attempt = 0;
      attempt < 12 &&
          painter.width + math.max(36, size * .6) > maxWidth + .001 &&
          size > 1;
      attempt++
    ) {
      size = math.max(
        1,
        size * maxWidth * .995 / (painter.width + math.max(36, size * .6)),
      );
      painter.dispose();
      painter = measure(size);
    }
    while (painter.height > maxHeight && size > 1) {
      size = math.max(1, size * .9);
      painter.dispose();
      painter = measure(size, width: maxWidth);
    }
    // Reserve editing/caret space in the same coordinate system as the text.
    final width = math.min(
          maxWidth,
          math.max(36.0, painter.width + math.max(36, size * .6)),
        ),
        height = math.max(24.0, painter.height + math.max(16, size * .25));
    painter.dispose();
    final center = Offset(l.x + l.w / 2, l.y + l.h / 2);
    l.size = size;
    l.w = width / 1200;
    l.h = height / (1200 / p.ratio);
    l.x = (center.dx - l.w / 2).clamp(0.0, math.max(0.0, 1 - l.w));
    l.y = (center.dy - l.h / 2).clamp(0.0, math.max(0.0, 1 - l.h));
    l.scaleText = true;
    l.preserveAspect = true;
    return l;
  }
}
