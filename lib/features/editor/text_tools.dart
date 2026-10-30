import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:get/get.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/font_catalog.dart';
import '../../core/utils/variables.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/option_pill.dart';
import 'editor_controller.dart';
import 'font_picker.dart';

const editorColors = [
  0xff111b21,
  0xffffffff,
  0xff008069,
  0xff25d366,
  0xffd9fdd3,
  0xffe53935,
  0xffff7043,
  0xffffb300,
  0xffffeb3b,
  0xff8bc34a,
  0xff00acc1,
  0xff1976d2,
  0xff5e35b1,
  0xff8e24aa,
  0xffec407a,
  0xff795548,
];
void openColorSheet(EditorController c) {
  showAppSheet('Text / element color', _ColorInput(controller: c));
}

class _ColorInput extends StatefulWidget {
  const _ColorInput({required this.controller});
  final EditorController controller;
  @override
  State<_ColorInput> createState() => _ColorInputState();
}

class _ColorInputState extends State<_ColorInput> {
  late final input = TextEditingController(
    text:
        '#${widget.controller.selectedLayer.value!.color.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
  );
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Obx(
          () => ColorPicker(
            pickerColor: Color(c.selectedLayer.value?.color ?? 0xff111b21),
            onColorChanged: (color) {
              c.edit((l) => l.color = color.toARGB32());
              input.text =
                  '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
            },
            enableAlpha: false,
          ),
        ),
        TextField(
          key: const ValueKey('hex-color-input'),
          controller: input,
          decoration: const InputDecoration(
            labelText: 'HEX color',
            hintText: '#008069',
          ),
          onChanged: (value) {
            final raw = value.trim().replaceFirst('#', '');
            if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(raw)) {
              c.edit((l) => l.color = 0xff000000 | int.parse(raw, radix: 16));
            } else if (RegExp(r'^[0-9a-fA-F]{8}$').hasMatch(raw)) {
              c.edit((l) => l.color = int.parse(raw, radix: 16));
            }
          },
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => Get.back(),
            child: const Text('Done'),
          ),
        ),
      ],
    );
  }
}

class InlineTextToolBar extends StatelessWidget {
  const InlineTextToolBar({super.key, required this.controller});
  final EditorController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller, l = c.selectedLayer.value!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              IconButton(
                tooltip: 'Finish text editing',
                onPressed: c.endTextEdit,
                icon: const AppIcon('close', size: 18),
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: () => c.showPanel('font'),
                        child: const Tooltip(
                          message: 'Font family',
                          child: AppIcon('font'),
                        ),
                      ),
                      TextButton(
                        onPressed: () => c.showPanel('size'),
                        child: Text('${l.size.round()}'),
                      ),
                      _InlineStyle(
                        'B',
                        l.bold,
                        () => c.edit((l) => l.bold = !l.bold),
                        weight: FontWeight.bold,
                      ),
                      _InlineStyle(
                        'I',
                        l.italic,
                        () => c.edit((l) => l.italic = !l.italic),
                        italic: true,
                      ),
                      _InlineStyle(
                        'U',
                        l.underline,
                        () => c.edit((l) => l.underline = !l.underline),
                        underline: true,
                      ),
                      for (final align in [
                        'left',
                        'center',
                        'right',
                        'justify',
                      ])
                        _FormatIcon(
                          'align-$align',
                          'Align $align',
                          l.align == align,
                          () => c.edit((l) => l.align = align),
                        ),
                      TextButton(
                        onPressed: () => c.showPanel('color'),
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: Color(l.color),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => c.showPanel('advanced'),
                        child: const Tooltip(
                          message: 'Text spacing',
                          child: AppIcon('spacing'),
                        ),
                      ),
                      TextButton(
                        onPressed: () => c.showPanel('format'),
                        child: const Text('Format'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineStyle extends StatelessWidget {
  const _InlineStyle(
    this.label,
    this.active,
    this.tap, {
    this.weight = FontWeight.w500,
    this.italic = false,
    this.underline = false,
    this.strike = false,
  });
  final String label;
  final bool active, italic, underline, strike;
  final VoidCallback tap;
  final FontWeight weight;
  @override
  Widget build(BuildContext context) => _FormatIcon(
    switch (label) {
      'B' => 'bold',
      'I' => 'italic',
      'U' => 'underline',
      _ => 'strike',
    },
    switch (label) {
      'B' => 'Bold',
      'I' => 'Italic',
      'U' => 'Underline',
      _ => 'Strikethrough',
    },
    active,
    tap,
  );
}

class _FormatIcon extends StatelessWidget {
  const _FormatIcon(this.icon, this.label, this.active, this.tap);
  final String icon, label;
  final bool active;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: active,
    child: IconButton(
      tooltip: label,
      onPressed: tap,
      style: IconButton.styleFrom(
        minimumSize: const Size(44, 44),
        backgroundColor:
            active ? Theme.of(context).colorScheme.primaryContainer : null,
      ),
      icon: AppIcon(icon, size: 21),
    ),
  );
}

class EditorToolPanel extends StatelessWidget {
  const EditorToolPanel({super.key, required this.controller});
  final EditorController controller;
  Widget slider(
    String title,
    double value,
    double min,
    double max,
    void Function(LayerModel, double) set,
  ) {
    final c = controller;
    return Row(
      children: [
        SizedBox(
          width: 94,
          child: Text(title, style: const TextStyle(fontSize: 12)),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChangeStart: (_) => c.beginTransform(keepText: true),
            onChanged: (v) {
              final layer = c.selectedLayer.value!.copy();
              set(layer, v);
              c.updateTransform(layer);
            },
            onChangeEnd: (_) => c.endTransform(),
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(
            value.toStringAsFixed(value.abs() < 4 ? 1 : 0),
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final c = controller, l = c.selectedLayer.value;
    final panel = c.textPanel.value;
    if (l == null || panel.isEmpty) {
      return const SizedBox.shrink();
    }
    Widget content;
    if (panel == 'font') {
      return SizedBox(
        height: 64,
        child: Row(
          children: [
            Expanded(
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(8),
                children: [
                  for (final font in FontCatalog.bundled.take(15))
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: TextButton(
                        style: TextButton.styleFrom(
                          backgroundColor:
                              l.font == font
                                  ? Theme.of(
                                    context,
                                  ).colorScheme.primaryContainer
                                  : null,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () => c.edit((l) => l.font = font),
                        child: Text(
                          font,
                          style: TextStyle(fontFamily: font, fontSize: 16),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'All fonts',
              onPressed: () => openFontSheet(c),
              icon: const AppIcon('up'),
            ),
          ],
        ),
      );
    }
    if (panel == 'color') {
      return SizedBox(
        height: 64,
        child: Row(
          children: [
            IconButton(
              tooltip: 'Color picker',
              onPressed: () => openColorSheet(c),
              icon: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: Color(l.color),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final value in editorColors)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 12,
                      ),
                      child: InkWell(
                        onTap: () => c.edit((l) => l.color = value),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          width: 36,
                          decoration: BoxDecoration(
                            color: Color(value),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color:
                                  l.color == value
                                      ? Theme.of(context).colorScheme.primary
                                      : Theme.of(
                                        context,
                                      ).colorScheme.outlineVariant,
                              width: l.color == value ? 3 : 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'More colors',
              onPressed: () => openColorSheet(c),
              icon: const AppIcon('up'),
            ),
          ],
        ),
      );
    }
    if (panel == 'size') {
      content = slider('Font size', l.size, 4, 240, (l, v) => l.size = v);
    } else if (panel == 'format') {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text('Format', style: Theme.of(context).textTheme.titleSmall),
              const Spacer(),
              IconButton(
                tooltip: 'Hide format',
                onPressed: () => c.textPanel.value = '',
                icon: const AppIcon('check'),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _InlineStyle(
                'B',
                l.bold,
                () => c.edit((l) => l.bold = !l.bold),
                weight: FontWeight.bold,
              ),
              _InlineStyle(
                'I',
                l.italic,
                () => c.edit((l) => l.italic = !l.italic),
                italic: true,
              ),
              _InlineStyle(
                'U',
                l.underline,
                () => c.edit((l) => l.underline = !l.underline),
                underline: true,
              ),
              _InlineStyle(
                'S',
                l.strike,
                () => c.edit((l) => l.strike = !l.strike),
                strike: true,
              ),
              for (final entry
                  in {
                    'none': 'Aa',
                    'upper': 'ABC',
                    'lower': 'abc',
                    'title': 'Title',
                  }.entries)
                OptionPill(
                  label: entry.value,
                  selected: l.textCase == entry.key,
                  onTap: () => c.edit((l) => l.textCase = entry.key),
                  compact: true,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            children: [
              for (final align in ['left', 'center', 'right', 'justify'])
                _FormatIcon(
                  'align-$align',
                  'Align $align',
                  l.align == align,
                  () => c.edit((l) => l.align = align),
                ),
            ],
          ),
        ],
      );
    } else if (panel == 'styles') {
      content = Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final style in [
            'Title',
            'Subtitle',
            'Body',
            'Caption',
            'Handwritten',
          ])
            ActionChip(
              label: Text(style),
              onPressed:
                  () => c.edit((l) {
                    l.size = switch (style) {
                      'Title' => 96,
                      'Subtitle' => 64,
                      'Body' => 48,
                      'Caption' => 32,
                      _ => 64,
                    };
                    l.bold = style == 'Title' || style == 'Subtitle';
                    l.font =
                        style == 'Handwritten' ? 'Dancing Script' : 'Inter';
                    l.italic = false;
                    l.autoFit = false;
                  }),
            ),
          FilterChip(
            label: const Text('Shadow'),
            showCheckmark: false,
            selected: l.shadow,
            onSelected: (v) => c.edit((l) => l.shadow = v),
          ),
        ],
      );
    } else if (panel == 'advanced') {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          slider('Letter spacing', l.spacing, -2, 20, (l, v) => l.spacing = v),
          slider(
            'Word spacing',
            l.wordSpacing,
            0,
            30,
            (l, v) => l.wordSpacing = v,
          ),
          slider(
            'Line height',
            l.lineHeight,
            .7,
            3,
            (l, v) => l.lineHeight = v,
          ),
          Wrap(
            children: [
              OptionPill(
                label: 'Auto-fit ${l.autoFit ? 'on' : 'off'}',
                selected: l.autoFit,
                onTap: () => c.edit((l) => l.autoFit = !l.autoFit),
                compact: true,
              ),
              OptionPill(
                label: 'Scale text ${l.scaleText ? 'on' : 'off'}',
                selected: l.scaleText,
                onTap: () => c.edit((l) => l.scaleText = !l.scaleText),
                compact: true,
              ),
            ],
          ),
          if (l.autoFit)
            slider('Minimum size', l.minSize, 4, 40, (l, v) => l.minSize = v),
        ],
      );
    } else if (panel == 'transparency') {
      content = slider(
        'Transparency',
        (1 - l.opacity) * 100,
        0,
        100,
        (l, v) => l.opacity = 1 - v / 100,
      );
    } else if (panel == 'layers') {
      c.flow.revision.value;
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final layer in c.flow.visibleLayers.reversed)
            ListTile(
              dense: true,
              selected: layer.id == l.id,
              leading: AppIcon(
                layer.type == 'text'
                    ? 'text'
                    : layer.type == 'qr'
                    ? 'qr'
                    : 'image',
                size: 18,
              ),
              title: Text(
                layer.type == 'text'
                    ? Variables.resolve(
                      layer.text,
                      c.flow.recipient?.cells ?? {},
                      c.flow.page.value,
                      c.flow.p.name,
                    )
                    : layer.isArtwork && layer.text.isNotEmpty
                    ? layer.text
                    : layer.type,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Move layer up',
                    onPressed: () => c.reorderLayer(layer.id, true),
                    icon: const AppIcon('up', size: 20),
                  ),
                  IconButton(
                    tooltip: 'Move layer down',
                    onPressed: () => c.reorderLayer(layer.id, false),
                    icon: const AppIcon('down', size: 20),
                  ),
                ],
              ),
              onTap: () {
                c.select(layer);
                c.textPanel.value = 'layers';
              },
            ),
        ],
      );
    } else if (panel == 'position') {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (var y = 0; y < 3; y++)
                for (var x = 0; x < 3; x++)
                  SizedBox(
                    width: 100,
                    child: TextButton(
                      onPressed:
                          () => c.edit((l) {
                            l.x = x * (1 - l.w) / 2;
                            l.y = y * (1 - l.h) / 2;
                          }),
                      child: Text(
                        "${['Top', 'Middle', 'Bottom'][y]} ${['left', 'center', 'right'][x]}",
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
            ],
          ),
          slider(
            'Rotation',
            l.angle * 180 / math.pi,
            -180,
            180,
            (l, v) => l.angle = v * math.pi / 180,
          ),
          TextButton(
            onPressed: () => c.edit((l) => l.angle = 0),
            child: const Text('Reset rotation'),
          ),
        ],
      );
    } else if (panel == 'nudge') {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            children: [
              for (final step in [1, 5, 10])
                OptionPill(
                  label: '$step px',
                  selected: c.nudgeStep.value == step,
                  onTap: () => c.nudgeStep.value = step,
                  compact: true,
                ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final direction in ['back', 'up', 'down', 'next'])
                IconButton(
                  tooltip: 'Nudge $direction',
                  onPressed:
                      () => c.edit((l) {
                        final x = c.nudgeStep.value / 1200,
                            y = x * c.flow.p.ratio;
                        if (direction == 'back') {
                          l.x -= x;
                        }
                        if (direction == 'next') {
                          l.x += x;
                        }
                        if (direction == 'up') {
                          l.y -= y;
                        }
                        if (direction == 'down') {
                          l.y += y;
                        }
                      }),
                  icon: AppIcon(direction),
                ),
            ],
          ),
        ],
      );
    } else {
      return const SizedBox.shrink();
    }
    final maximum = math.max(
      70.0,
      math.min(
        220.0,
        MediaQuery.sizeOf(context).height -
            MediaQuery.viewInsetsOf(context).bottom -
            150,
      ),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maximum),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: content,
      ),
    );
  });
}
