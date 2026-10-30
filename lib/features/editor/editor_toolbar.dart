import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../domain/entities/project.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/utils/feedback.dart';
import 'editor_controller.dart';
import 'code_style_sheet.dart';
import 'text_tools.dart';

class DefaultToolBar extends StatelessWidget {
  const DefaultToolBar({super.key, required this.controller});
  final EditorController controller;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border(
        top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 66,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Tool('text', 'Text', () => controller.addText()),
                Tool('image', 'Images', () => controller.addImage()),
                Tool('qr', 'QR code', controller.addQr),
                Tool('barcode', 'Barcode', controller.addBarcode),
                Tool('pen', 'Signature', () => controller.signature()),
                Tool('shape', 'Shapes', controller.shape),
                Tool('text', 'Watermark', controller.watermark),
                Tool('save', 'Save', () async {
                  await controller.flow.flush();
                  notice('Project saved');
                }),
              ],
            ),
          ),
        ),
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
  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EditorToolPanel(controller: c),
          if (c.editingText.value)
            InlineTextToolBar(controller: c)
          else
            SizedBox(
              height: 76,
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Close tools',
                    onPressed: () => c.select(null),
                    icon: const AppIcon('close', size: 19),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          if (layer.type == 'text') ...[
                            Tool('text', 'Edit', () => c.beginTextEdit()),
                            Tool('font', 'Font', () => c.showPanel('font')),
                            Tool(
                              'text',
                              'Text styles',
                              () => c.showPanel('styles'),
                            ),
                            Tool('text', 'Size', () => c.showPanel('size')),
                            Tool('color', 'Colors', () => c.showPanel('color')),
                            Tool('text', 'Format', () => c.showPanel('format')),
                            Tool(
                              'more',
                              'Advanced',
                              () => c.showPanel('advanced'),
                            ),
                          ] else if (layer.isArtwork) ...[
                            if (layer.type == 'signature')
                              Tool(
                                'pen',
                                'Redraw',
                                () => c.signature(replace: true),
                              )
                            else
                              Tool(
                                'image',
                                'Replace',
                                () => c.addImage(replace: true),
                              ),
                            Tool('crop', 'Crop', c.startCrop),
                            Tool(
                              'fit',
                              layer.preserveAspect ? 'Proportions' : 'Freeform',
                              c.toggleImageProportions,
                            ),
                            Tool('fit', 'Fit', () async {
                              final current = c.captureContext();
                              final fit = await chooseOption('Image fit', {
                                'contain': 'Contain',
                                'cover': 'Cover',
                                'stretch': 'Stretch',
                              });
                              if (fit != null &&
                                  current() &&
                                  c.selectedLayer.value?.id == layer.id) {
                                c.edit((l) => l.fit = fit);
                              }
                            }),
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
                            if (layer.type == 'signature')
                              Tool('color', 'Color', () => openColorSheet(c)),
                            Tool('file', 'Link column', () async {
                              final current = c.captureContext();
                              final column =
                                  await chooseOption('Photo column', {
                                    '': 'Static image',
                                    for (final header in c.flow.p.headers)
                                      header: header,
                                  });
                              if (column != null &&
                                  current() &&
                                  c.selectedLayer.value?.id == layer.id) {
                                c.edit((l) => l.column = column);
                                c.loadImages();
                              }
                            }),
                          ] else if (layer.type == 'watermark') ...[
                            Tool('text', 'Watermark', c.watermark),
                          ] else if (layer.type == 'qr') ...[
                            Tool('qr', 'Edit', c.editQr),
                            Tool(
                              'settings',
                              'Code options',
                              () => openCodeStyle(c),
                            ),
                            Tool('color', 'Colors', () => c.showPanel('color')),
                          ] else ...[
                            Tool('color', 'Colors', () => c.showPanel('color')),
                          ],
                          Tool(
                            'image',
                            'Transparency',
                            () => c.showPanel('transparency'),
                          ),
                          Tool('more', 'Layers', () => c.showPanel('layers')),
                          Tool(
                            'fit',
                            'Position',
                            () => c.showPanel('position'),
                          ),
                          Tool('next', 'Nudge', () => c.showPanel('nudge')),
                          if (c.flow.pageOnly.value)
                            Tool(
                              'share',
                              'Apply to all',
                              () => c.flow.promote(layer),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class CropToolBar extends StatelessWidget {
  const CropToolBar({super.key, required this.controller});
  final EditorController controller;
  @override
  Widget build(BuildContext context) => Container(
    height: 106,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    color: Theme.of(context).colorScheme.surface,
    child: Column(
      children: [
        Expanded(
          child: Row(
            children: [
              const AppIcon('crop'),
              const SizedBox(width: 8),
              const Text('Image zoom'),
              Expanded(
                child: Obx(
                  () => Slider(
                    key: const ValueKey('crop-zoom'),
                    value: controller.cropZoom.value,
                    min: 1,
                    max: 8,
                    onChanged: controller.setCropZoom,
                  ),
                ),
              ),
              TextButton(
                onPressed: controller.resetCrop,
                child: const Text('Reset'),
              ),
            ],
          ),
        ),
        Row(
          children: [
            TextButton(
              key: const ValueKey('cancel-crop'),
              onPressed: controller.cancelCrop,
              child: const Text('Cancel'),
            ),
            const Spacer(),
            const Flexible(
              child: Text(
                'Drag image to reposition',
                style: TextStyle(fontSize: 11),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              key: const ValueKey('apply-crop'),
              onPressed: controller.applyCrop,
              child: const Text('Apply'),
            ),
          ],
        ),
      ],
    ),
  );
}
