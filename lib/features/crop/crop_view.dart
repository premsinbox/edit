import '../../core/widgets/bento_widgets.dart';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'crop_controller.dart';
import 'code_setup.dart';
import '../../core/widgets/flow_scaffold.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/option_pill.dart';
import '../../core/widgets/canvas_handle.dart';
import '../../domain/entities/element_geometry.dart';

class CropView extends GetView<CropController> {
  const CropView({super.key});
  @override
  Widget build(BuildContext context) =>
      controller.flow.p.isCodeGeneration
          ? FlowScaffold(
            title: 'Code setup',
            body: CodeSetup(flow: controller.flow),
            bottom: Padding(
              padding: const EdgeInsets.all(16),
              child: Obx(() {
                controller.flow.revision.value;
                return SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed:
                        controller.flow.p.codeLayout.error == null
                            ? () => controller.flow.go(1)
                            : null,
                    child: const Text('Next: Data'),
                  ),
                );
              }),
            ),
          )
          : FlowScaffold(
            title: 'Images & crop',
            body: LayoutBuilder(
              builder:
                  (context, limits) => SingleChildScrollView(
                    child: SizedBox(
                      height: math.max(440, limits.maxHeight),
                      child: Obx(() {
                        controller.flow.revision.value;
                        final c = controller, image = c.image;
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Master design',
                                      style:
                                          Theme.of(
                                            context,
                                          ).textTheme.titleMedium,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Undo image change',
                                    onPressed: () {
                                      c.flow.undo();
                                      c.selected.value = 0;
                                      c.ratio.value =
                                          c.image?.cropMode ?? 'Original';
                                    },
                                    icon: const AppIcon('undo'),
                                  ),
                                  IconButton(
                                    tooltip: 'Gallery',
                                    onPressed:
                                        c.busy.value
                                            ? null
                                            : () => c.pick('gallery'),
                                    icon: const AppIcon('image'),
                                  ),
                                  IconButton(
                                    tooltip: 'Camera',
                                    onPressed:
                                        c.busy.value
                                            ? null
                                            : () => c.pick('camera'),
                                    icon: const AppIcon('camera'),
                                  ),
                                  IconButton(
                                    tooltip: 'Files',
                                    onPressed:
                                        c.busy.value
                                            ? null
                                            : () => c.pick('files'),
                                    icon: const AppIcon('file'),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child:
                                  c.busy.value
                                      ? const Center(
                                        child: CircularProgressIndicator(),
                                      )
                                      : image == null
                                      ? Center(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const AppIcon('image', size: 52),
                                            const SizedBox(height: 12),
                                            const Text(
                                              'Add your master design',
                                            ),
                                            const SizedBox(height: 12),
                                            FilledButton(
                                              onPressed: c.addSources,
                                              child: const Text('Add images'),
                                            ),
                                          ],
                                        ),
                                      )
                                      : _MasterCropWorkspace(
                                        controller: c,
                                        key: ValueKey(image.id),
                                      ),
                            ),
                            if (image != null) ...[
                              Row(
                                children: [
                                  const SizedBox(width: 12),
                                  const Expanded(
                                    child: Text(
                                      'Hold an image to reorder',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      c.selecting.toggle();
                                      c.marked.clear();
                                    },
                                    child: Text(
                                      c.selecting.value ? 'Cancel' : 'Select',
                                    ),
                                  ),
                                  if (c.selecting.value)
                                    IconButton(
                                      tooltip: 'Delete selected images',
                                      onPressed:
                                          c.marked.isEmpty
                                              ? null
                                              : c.removeSelected,
                                      icon: const AppIcon('delete'),
                                    ),
                                  IconButton(
                                    tooltip: 'Add images',
                                    onPressed: c.addSources,
                                    icon: const AppIcon('add'),
                                  ),
                                ],
                              ),
                              SizedBox(
                                height: 76,
                                child: ReorderableListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  buildDefaultDragHandles: false,
                                  onReorder: c.reorder,
                                  itemCount: c.flow.p.images.length,
                                  itemBuilder: (context, i) {
                                    final item = c.flow.p.images[i];
                                    final active =
                                        c.selecting.value
                                            ? c.marked.contains(item.id)
                                            : c.selected.value == i;
                                    return ReorderableDelayedDragStartListener(
                                      key: ValueKey(item.id),
                                      index: i,
                                      child: GestureDetector(
                                        onTap: () => c.selectImage(i),
                                        child: Container(
                                          width: 70,
                                          margin: const EdgeInsets.fromLTRB(
                                            6,
                                            2,
                                            0,
                                            6,
                                          ),
                                          padding: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color:
                                                  active
                                                      ? Theme.of(
                                                        context,
                                                      ).colorScheme.primary
                                                      : Colors.transparent,
                                              width: 2,
                                            ),
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              5,
                                            ),
                                            child: Image.file(
                                              File(item.path),
                                              cacheWidth: 160,
                                              fit: BoxFit.cover,
                                              errorBuilder:
                                                  (_, __, ___) =>
                                                      const AppIcon('image'),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              SizedBox(
                                height: 46,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  children: [
                                    for (final label in [
                                      'Original',
                                      'Custom',
                                      '16:9',
                                      '4:3',
                                      '1:1',
                                      '4:5',
                                      '9:16',
                                      'Landscape',
                                      'Portrait',
                                    ])
                                      OptionPill(
                                        label: label,
                                        selected: c.ratio.value == label,
                                        onTap: () => c.setRatio(label),
                                        compact: true,
                                      ),
                                  ],
                                ),
                              ),
                              AppSwitchTile(
                                dense: true,
                                title: const Text(
                                  'Apply crop to all images',
                                  style: TextStyle(fontSize: 13),
                                ),
                                value: c.applyAll.value,
                                onChanged: (v) => c.applyAll.value = v,
                              ),
                            ],
                          ],
                        );
                      }),
                    ),
                  ),
            ),
            bottom: Padding(
              padding: const EdgeInsets.all(12),
              child: Obx(() {
                controller.flow.revision.value;
                return SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed:
                        controller.flow.p.images.isEmpty
                            ? null
                            : () => controller.flow.go(1),
                    child: const Text('Next: Data'),
                  ),
                );
              }),
            ),
          );
}

class _MasterCropWorkspace extends StatefulWidget {
  const _MasterCropWorkspace({super.key, required this.controller});
  final CropController controller;
  @override
  State<_MasterCropWorkspace> createState() => _MasterCropWorkspaceState();
}

class _MasterCropWorkspaceState extends State<_MasterCropWorkspace> {
  final key = GlobalKey();
  Size imageSize = Size.zero, viewport = Size.zero;
  Offset startFocal = Offset.zero, anchor = Offset.zero;
  List<double> initial = const [0, 0, 1, 1];
  double startScale = 1, baseline = 1;
  int count = 0;
  bool multi = false, changed = false;
  CropController get c => widget.controller;
  Offset local(Offset global) {
    final box = key.currentContext!.findRenderObject() as RenderBox;
    return MatrixUtils.transformPoint(
          Matrix4.inverted(c.transform.value),
          box.globalToLocal(global),
        ) -
        Offset(
          (viewport.width - imageSize.width) / 2,
          (viewport.height - imageSize.height) / 2,
        );
  }

  void commit(List<double> rect) {
    if (!changed) {
      c.flow.snapshot();
      changed = true;
    }
    c.setCrop(rect, history: false);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limits) {
      final img = c.image!;
      viewport = limits.biggest;
      final width = math
          .min(
            limits.maxWidth - 40,
            (limits.maxHeight - 24) * img.width / img.height,
          )
          .clamp(20.0, double.infinity);
      imageSize = Size(width, width * img.height / img.width);
      return Container(
        key: key,
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onDoubleTap: () => c.transform.value = Matrix4.identity(),
                onScaleStart: (d) {
                  initial = List.of(c.image!.crop);
                  startFocal = local(d.focalPoint);
                  startScale = c.transform.value.getMaxScaleOnAxis();
                  anchor = MatrixUtils.transformPoint(
                    Matrix4.inverted(c.transform.value),
                    d.localFocalPoint,
                  );
                  count = d.pointerCount;
                  baseline = 1;
                  multi = count > 1;
                  changed = false;
                },
                onScaleUpdate: (d) {
                  if (d.pointerCount > 1) {
                    multi = true;
                  }
                  if (count != d.pointerCount) {
                    startScale = c.transform.value.getMaxScaleOnAxis();
                    baseline = d.scale;
                    anchor = MatrixUtils.transformPoint(
                      Matrix4.inverted(c.transform.value),
                      d.localFocalPoint,
                    );
                    count = d.pointerCount;
                  }
                  if (multi) {
                    final scale = (startScale * d.scale / baseline).clamp(
                      .5,
                      6.0,
                    );
                    final offset = d.localFocalPoint - anchor * scale;
                    c.transform.value =
                        Matrix4.identity()
                          ..scaleByDouble(scale, scale, scale, 1)
                          ..setTranslationRaw(offset.dx, offset.dy, 0);
                  } else {
                    final delta = local(d.focalPoint) - startFocal;
                    commit([
                      (initial[0] + delta.dx / imageSize.width).clamp(
                        0,
                        1 - initial[2],
                      ),
                      (initial[1] + delta.dy / imageSize.height).clamp(
                        0,
                        1 - initial[3],
                      ),
                      initial[2],
                      initial[3],
                    ]);
                  }
                },
                child: ClipRect(
                  child: AnimatedBuilder(
                    animation: c.transform,
                    builder:
                        (_, child) => Transform(
                          transform: c.transform.value,
                          child: child,
                        ),
                    child: Center(
                      child: SizedBox(
                        width: imageSize.width,
                        height: imageSize.height,
                        child: Obx(() {
                          c.flow.revision.value;
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: Image.file(
                                  File(img.path),
                                  filterQuality: FilterQuality.high,
                                  fit: BoxFit.fill,
                                  cacheWidth: 3000,
                                ),
                              ),
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: CustomPaint(
                                    painter: CropOverlay(img.crop),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: AnimatedBuilder(
                animation: c.transform,
                builder:
                    (_, __) => Obx(() {
                      c.flow.revision.value;
                      final rect = img.crop;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          for (final handle in ElementHandle.values)
                            Builder(
                              builder: (context) {
                                final point = MatrixUtils.transformPoint(
                                  c.transform.value,
                                  Offset(
                                    (viewport.width - imageSize.width) / 2 +
                                        (rect[0] +
                                                (handle.dx + 1) / 2 * rect[2]) *
                                            imageSize.width,
                                    (viewport.height - imageSize.height) / 2 +
                                        (rect[1] +
                                                (handle.dy + 1) / 2 * rect[3]) *
                                            imageSize.height,
                                  ),
                                );
                                return Positioned(
                                  left: point.dx - 16,
                                  top: point.dy - 16,
                                  width: 32,
                                  height: 32,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onPanDown: (d) {
                                      initial = List.of(img.crop);
                                      startFocal = local(d.globalPosition);
                                      changed = false;
                                    },
                                    onPanUpdate:
                                        (d) => commit(
                                          c.resize(
                                            initial,
                                            handle,
                                            local(d.globalPosition) -
                                                startFocal,
                                            imageSize,
                                          ),
                                        ),
                                    child: const CanvasHandleKnob(),
                                  ),
                                );
                              },
                            ),
                        ],
                      );
                    }),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class CropOverlay extends CustomPainter {
  CropOverlay(this.r);
  final List<double> r;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      r[0] * size.width,
      r[1] * size.height,
      r[2] * size.width,
      r[3] * size.height,
    );
    canvas.drawPath(
      Path()
        ..addRect(Offset.zero & size)
        ..addRect(rect)
        ..fillType = PathFillType.evenOdd,
      Paint()..color = Colors.black.withValues(alpha: .42),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..isAntiAlias = true
        ..color = CanvasSelectionStyle.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
    for (var n = 1; n < 3; n++) {
      canvas.drawLine(
        Offset(rect.left + rect.width * n / 3, rect.top),
        Offset(rect.left + rect.width * n / 3, rect.bottom),
        Paint()..color = Colors.white54,
      );
      canvas.drawLine(
        Offset(rect.left, rect.top + rect.height * n / 3),
        Offset(rect.right, rect.top + rect.height * n / 3),
        Paint()..color = Colors.white54,
      );
    }
  }

  @override
  bool shouldRepaint(CropOverlay old) => true;
}
