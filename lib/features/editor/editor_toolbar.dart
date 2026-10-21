import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:get/get.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/feedback.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/theme/app_theme.dart';
import 'editor_controller.dart';
import 'font_picker.dart';

class DefaultToolBar extends StatelessWidget {
  const DefaultToolBar({super.key, required this.controller});
  final EditorController controller;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: const Border(top: BorderSide(color: AppTheme.divider)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Tool('text', 'Text', () => controller.addText()),
              Tool('image', 'Logo', () => controller.addImage()),
              Tool('qr', 'QR code', controller.addQr),
              Tool('pen', 'Signature', () => controller.signature()),
              Tool('shape', 'Shapes', controller.shape),
              Tool('save', 'Save', () async {
                await controller.flow.flush();
                notice('Project saved');
              }),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => controller.flow.go(3),
            child: const Text('Next: Preview'),
          ),
        ),
      ],
    ),
  );
}

class EditToolBar extends StatelessWidget {
  const EditToolBar({super.key, required this.controller, required this.layer});
  final EditorController controller;
  final LayerModel layer;
  void number(
    String title,
    double initial,
    double min,
    double max,
    void Function(LayerModel, double) update,
  ) {
    Get.bottomSheet(
      SafeArea(
        child: Container(
          padding: const EdgeInsets.all(20),
          color: Get.theme.colorScheme.surface,
          child: StatefulBuilder(
            builder:
                (context, set) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title),
                    Slider(
                      value: initial.clamp(min, max),
                      min: min,
                      max: max,
                      onChanged: (v) {
                        set(() => initial = v);
                        controller.edit((l) => update(l, v));
                      },
                    ),
                    Text(initial.toStringAsFixed(1)),
                    TextButton(
                      onPressed: () => Get.back(),
                      child: const Text('Done'),
                    ),
                  ],
                ),
          ),
        ),
      ),
    );
  }

  void color() {
    Get.bottomSheet(
      SafeArea(
        child: Container(
          color: Get.theme.colorScheme.surface,
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ColorPicker(
                  pickerColor: Color(layer.color),
                  onColorChanged:
                      (c) => controller.edit((l) => l.color = c.toARGB32()),
                  enableAlpha: false,
                ),
                FilledButton(
                  onPressed: () => Get.back(),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> content() async {
    final value = await askText(
      layer.type == 'qr' ? 'QR content · supports {Column}' : 'Edit text',
      initial: layer.text,
      multiline: true,
    );
    if (value != null) {
      controller.edit((l) => l.text = value);
    }
  }

  Future<void> cropArtwork() async {
    if (layer.locked) {
      notice('Layer is locked');
      return;
    }
    if (layer.path.isEmpty) {
      return;
    }
    double left = 0, top = 0, right = 1, bottom = 1;
    final done = await Get.dialog<bool>(
      StatefulBuilder(
        builder:
            (context, set) => AlertDialog(
              title: const Text('Crop artwork'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.file(File(layer.path), height: 160),
                    const Text('Horizontal range'),
                    RangeSlider(
                      values: RangeValues(left, right),
                      onChanged:
                          (v) => set(() {
                            left = v.start;
                            right = v.end;
                          }),
                    ),
                    const Text('Vertical range'),
                    RangeSlider(
                      values: RangeValues(top, bottom),
                      onChanged:
                          (v) => set(() {
                            top = v.start;
                            bottom = v.end;
                          }),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Get.back(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Get.back(result: true),
                  child: const Text('Crop'),
                ),
              ],
            ),
      ),
    );
    if (done != true || right - left < .01 || bottom - top < .01) {
      return;
    }
    try {
      final codec = await ui.instantiateImageCodec(
        await File(layer.path).readAsBytes(),
      );
      final image = (await codec.getNextFrame()).image;
      final width = ((right - left) * image.width).round();
      final height = ((bottom - top) * image.height).round();
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        image,
        Rect.fromLTRB(
          left * image.width,
          top * image.height,
          right * image.width,
          bottom * image.height,
        ),
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        Paint(),
      );
      final picture = recorder.endRecording();
      final cropped = await picture.toImage(width, height);
      final data = await cropped.toByteData(format: ui.ImageByteFormat.png);
      final path =
          '${controller.flow.repository.root.path}/${newId()}_crop.png';
      await File(path).writeAsBytes(data!.buffer.asUint8List());
      controller.edit((l) => l.path = path);
      await controller.loadImages();
      image.dispose();
      cropped.dispose();
      picture.dispose();
      codec.dispose();
    } catch (e) {
      notice('Crop failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Container(
      height: 106,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: const Border(top: BorderSide(color: AppTheme.divider)),
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: AppTheme.teal),
              tooltip: 'Done editing',
              onPressed: () => c.select(null),
              icon: const AppIcon('check', color: Colors.white),
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (layer.type == 'text') ...[
                    Tool('text', 'Content', content),
                    Tool(
                      'font',
                      'Font',
                      () => Get.bottomSheet(
                        FontPicker(controller: c),
                        isScrollControlled: true,
                        backgroundColor: Theme.of(context).colorScheme.surface,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    Tool(
                      'text',
                      '−',
                      () => c.edit((l) => l.size = (l.size - 1).clamp(1, 400)),
                    ),
                    Tool(
                      'text',
                      '${layer.size.round()} pt',
                      () => number(
                        'Font size',
                        layer.size,
                        4,
                        240,
                        (l, v) => l.size = v,
                      ),
                    ),
                    Tool(
                      'add',
                      '+',
                      () => c.edit((l) => l.size = (l.size + 1).clamp(1, 400)),
                    ),
                    Tool('color', 'Color', color),
                    Tool('text', 'Bold', () => c.edit((l) => l.bold = !l.bold)),
                    Tool(
                      'text',
                      'Italic',
                      () => c.edit((l) => l.italic = !l.italic),
                    ),
                    Tool(
                      'text',
                      'Underline',
                      () => c.edit((l) => l.underline = !l.underline),
                    ),
                    Tool(
                      'text',
                      'Align: ${layer.align}',
                      () => c.edit(
                        (l) =>
                            l.align =
                                ['left', 'center', 'right'][([
                                          'left',
                                          'center',
                                          'right',
                                        ].indexOf(l.align) +
                                        1) %
                                    3],
                      ),
                    ),
                    Tool(
                      'text',
                      'Spacing',
                      () => number(
                        'Letter spacing',
                        layer.spacing,
                        -2,
                        20,
                        (l, v) => l.spacing = v,
                      ),
                    ),
                    Tool(
                      'text',
                      'Line height',
                      () => number(
                        'Line height',
                        layer.lineHeight,
                        .7,
                        3,
                        (l, v) => l.lineHeight = v,
                      ),
                    ),
                    Tool(
                      'text',
                      'Min size',
                      () => number(
                        'Auto-fit minimum size',
                        layer.minSize,
                        4,
                        40,
                        (l, v) => l.minSize = v,
                      ),
                    ),
                    Tool(
                      'text',
                      'Shadow',
                      () => c.edit((l) => l.shadow = !l.shadow),
                    ),
                    Tool(
                      'text',
                      'Case: ${layer.textCase}',
                      () => c.edit(
                        (l) =>
                            l.textCase =
                                ['none', 'upper', 'lower', 'title'][([
                                          'none',
                                          'upper',
                                          'lower',
                                          'title',
                                        ].indexOf(l.textCase) +
                                        1) %
                                    4],
                      ),
                    ),
                  ] else if (layer.type == 'image') ...[
                    Tool('image', 'Replace', () => c.addImage(replace: true)),
                    Tool('crop', 'Crop', cropArtwork),
                    Tool(
                      'fit',
                      'Fit: ${layer.fit}',
                      () => c.edit(
                        (l) =>
                            l.fit =
                                ['contain', 'cover', 'stretch'][([
                                          'contain',
                                          'cover',
                                          'stretch',
                                        ].indexOf(l.fit) +
                                        1) %
                                    3],
                      ),
                    ),
                    Tool(
                      'image',
                      'Flip H',
                      () => c.edit((l) => l.flipX = !l.flipX),
                    ),
                    Tool(
                      'image',
                      'Flip V',
                      () => c.edit((l) => l.flipY = !l.flipY),
                    ),
                    Tool('file', 'Column', () async {
                      final col = await Get.dialog<String>(
                        SimpleDialog(
                          title: const Text('Photo column (local file paths)'),
                          children: [
                            SimpleDialogOption(
                              onPressed: () => Get.back(result: ''),
                              child: const Text('Static image'),
                            ),
                            for (final h in c.flow.p.headers)
                              SimpleDialogOption(
                                onPressed: () => Get.back(result: h),
                                child: Text(h),
                              ),
                          ],
                        ),
                      );
                      if (col != null) {
                        c.edit((l) => l.column = col);
                        await c.loadImages();
                      }
                    }),
                  ] else if (layer.type == 'qr') ...[
                    Tool('qr', 'Content', content),
                    Tool(
                      'fit',
                      'Size',
                      () => number('QR size', layer.w, .05, .8, (l, v) {
                        l.w = v;
                        l.h = v * c.flow.p.ratio;
                      }),
                    ),
                    Tool('color', 'Color', color),
                  ] else if (layer.type == 'signature') ...[
                    Tool('pen', 'Redraw', () => c.signature(replace: true)),
                    Tool('color', 'Color', color),
                    Tool(
                      'fit',
                      'Size',
                      () => number('Signature width', layer.w, .05, 1, (l, v) {
                        l.h *= v / l.w;
                        l.w = v;
                      }),
                    ),
                  ] else ...[
                    Tool('color', 'Color', color),
                    Tool(
                      'fit',
                      'Size',
                      () => number(
                        'Shape width',
                        layer.w,
                        .02,
                        1,
                        (l, v) => l.w = v,
                      ),
                    ),
                  ],
                  Tool(
                    'image',
                    'Opacity',
                    () => number(
                      'Opacity',
                      layer.opacity,
                      0,
                      1,
                      (l, v) => l.opacity = v,
                    ),
                  ),
                  Tool(
                    layer.locked ? 'lock' : 'unlock',
                    layer.locked ? 'Unlock' : 'Lock',
                    () =>
                        c.edit((l) => l.locked = !l.locked, allowLocked: true),
                  ),
                  Tool('next', 'Forward', () => c.order(true)),
                  Tool('back', 'Backward', () => c.order(false)),
                  Tool('copy', 'Duplicate', c.duplicate),
                  Tool('delete', 'Delete', c.delete),
                  if (c.flow.pageOnly.value)
                    Tool('check', 'Apply to all', () => c.flow.promote(layer)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
