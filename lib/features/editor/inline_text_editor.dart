import 'package:flutter/material.dart';
import '../../domain/entities/project.dart';
import 'editor_controller.dart';

class InlineTextEditor extends StatelessWidget {
  const InlineTextEditor({
    super.key,
    required this.controller,
    required this.layer,
    required this.canvas,
  });
  final EditorController controller;
  final LayerModel layer;
  final Size canvas;
  @override
  Widget build(BuildContext context) => Positioned(
    left: layer.x * canvas.width,
    top: layer.y * canvas.height,
    width: layer.w * canvas.width,
    height: layer.h * canvas.height,
    child: Transform.rotate(
      angle: layer.angle,
      child: MediaQuery.withNoTextScaling(
        child: TextField(
          key: const ValueKey('inline-canvas-text'),
          controller: controller.inlineText,
          focusNode: controller.inlineFocus,
          maxLines: null,
          expands: true,
          textAlignVertical: TextAlignVertical.center,
          textAlign: switch (layer.align) {
            'left' => TextAlign.left,
            'right' => TextAlign.right,
            'justify' => TextAlign.justify,
            _ => TextAlign.center,
          },
          style: TextStyle(
            fontFamily: layer.font,
            fontFamilyFallback: const [
              'Noto Sans Tamil',
              'Noto Sans Devanagari',
              'Noto Sans Telugu',
            ],
            fontSize: layer.size * canvas.width / 1200,
            fontWeight: layer.bold ? FontWeight.w700 : FontWeight.w400,
            fontStyle: layer.italic ? FontStyle.italic : FontStyle.normal,
            color: Color(layer.color),
            letterSpacing: layer.spacing * canvas.width / 1200,
            wordSpacing: layer.wordSpacing * canvas.width / 1200,
            height: layer.lineHeight,
            decoration: TextDecoration.combine([
              if (layer.underline) TextDecoration.underline,
              if (layer.strike) TextDecoration.lineThrough,
            ]),
          ),
          scrollPadding: EdgeInsets.zero,
          cursorColor: Theme.of(context).colorScheme.primary,
          decoration: const InputDecoration(
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: EdgeInsets.zero,
            isDense: true,
          ),
          onChanged: controller.updateInlineText,
        ),
      ),
    ),
  );
}
