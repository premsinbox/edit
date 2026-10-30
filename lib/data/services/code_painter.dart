import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../domain/entities/project.dart';
import 'code_service.dart';

void paintCode(
  Canvas canvas,
  Size size,
  LayerModel layer,
  String value, {
  ui.Image? logo,
  String? label,
}) {
  final options = layer.code;
  canvas.drawRect(
    Offset.zero & size,
    Paint()..color = Color(options.background),
  );
  try {
    final d = CodeService.drawing(
      value,
      options,
      size.width,
      size.height,
      label: label,
    );
    final paint =
        Paint()
          ..color = Color(layer.color)
          ..isAntiAlias = false;
    for (final bar in d.bars) {
      canvas.drawRect(
        Rect.fromLTWH(bar.left, bar.top, bar.width, bar.height),
        paint,
      );
    }
    if (options.kind == 'qr' && logo != null) {
      final side = size.shortestSide * .16,
          rect = Rect.fromCenter(
            center: Offset(
              size.width / 2,
              (size.height - (options.label ? d.fontSize * 1.6 : 0)) / 2,
            ),
            width: side,
            height: side,
          );
      canvas.drawRect(
        rect.inflate(2),
        Paint()..color = Color(options.background),
      );
      paintImage(
        canvas: canvas,
        rect: rect,
        image: logo,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      );
    }
    if (d.label.isNotEmpty) {
      final text = TextPainter(
        text: TextSpan(
          text: d.label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: d.fontSize,
            color: Color(layer.color),
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: size.width);
      text.paint(
        canvas,
        Offset((size.width - text.width) / 2, size.height - text.height),
      );
    }
  } catch (_) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xffffeeee),
    );
    final text = TextPainter(
      text: const TextSpan(
        text: 'Check code data',
        style: TextStyle(color: Colors.red, fontSize: 12),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);
    text.paint(canvas, Offset.zero);
  }
}

class CodePainter extends CustomPainter {
  CodePainter(this.layer, this.value, {this.logo});
  final LayerModel layer;
  final String value;
  final ui.Image? logo;
  @override
  void paint(Canvas canvas, Size size) =>
      paintCode(canvas, size, layer, value, logo: logo);
  @override
  bool shouldRepaint(covariant CodePainter old) => true;
}
