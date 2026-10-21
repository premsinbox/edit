import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'crop_controller.dart';
import '../../core/widgets/flow_scaffold.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/theme/app_theme.dart';

class CropView extends GetView<CropController> {
  const CropView({super.key});
  @override
  Widget build(BuildContext context) => FlowScaffold(
    title: 'Images & crop',
    body: LayoutBuilder(
      builder:
          (context, constraints) => SingleChildScrollView(
            child: SizedBox(
              height: math.max(460, constraints.maxHeight),
              child: Obx(() {
                controller.flow.revision.value;
                final image = controller.image;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Text(
                            'Your master design',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const Spacer(),
                          for (final source in ['gallery', 'camera', 'files'])
                            IconButton(
                              tooltip: source,
                              onPressed:
                                  controller.busy.value
                                      ? null
                                      : () => controller.pick(source),
                              icon: AppIcon(
                                source == 'gallery'
                                    ? 'image'
                                    : source == 'files'
                                    ? 'file'
                                    : 'camera',
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Container(
                        color: AppTheme.canvas,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(20),
                        child:
                            controller.busy.value
                                ? const CircularProgressIndicator()
                                : image == null
                                ? Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const AppIcon(
                                      'image',
                                      size: 64,
                                      color: AppTheme.teal,
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'Add one design or a whole batch',
                                    ),
                                    const SizedBox(height: 16),
                                    FilledButton(
                                      onPressed: () => controller.pick('files'),
                                      child: const Text('Choose images'),
                                    ),
                                  ],
                                )
                                : LayoutBuilder(
                                  builder: (context, c) {
                                    final aspect = image.width / image.height;
                                    final width =
                                        c.maxWidth < c.maxHeight * aspect
                                            ? c.maxWidth
                                            : c.maxHeight * aspect;
                                    return SizedBox(
                                      width: width,
                                      height: width / aspect,
                                      child: GestureDetector(
                                        onPanStart:
                                            (_) => controller.flow.snapshot(),
                                        onPanUpdate: (d) {
                                          final rect = List<double>.of(
                                            image.crop,
                                          );
                                          rect[0] = (rect[0] +
                                                  d.delta.dx / width)
                                              .clamp(0, 1 - rect[2]);
                                          rect[1] = (rect[1] +
                                                  d.delta.dy / (width / aspect))
                                              .clamp(0, 1 - rect[3]);
                                          controller.setCrop(
                                            rect,
                                            history: false,
                                          );
                                        },
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            Image.file(
                                              File(image.path),
                                              fit: BoxFit.contain,
                                              cacheWidth: 1200,
                                            ),
                                            CustomPaint(
                                              painter: CropOverlay(image.crop),
                                            ),
                                            ...List.generate(8, (i) {
                                              final r = image.crop;
                                              final points = [
                                                Offset(r[0], r[1]),
                                                Offset(r[0] + r[2] / 2, r[1]),
                                                Offset(r[0] + r[2], r[1]),
                                                Offset(
                                                  r[0] + r[2],
                                                  r[1] + r[3] / 2,
                                                ),
                                                Offset(
                                                  r[0] + r[2],
                                                  r[1] + r[3],
                                                ),
                                                Offset(
                                                  r[0] + r[2] / 2,
                                                  r[1] + r[3],
                                                ),
                                                Offset(r[0], r[1] + r[3]),
                                                Offset(r[0], r[1] + r[3] / 2),
                                              ];
                                              return Positioned(
                                                left: points[i].dx * width - 12,
                                                top:
                                                    points[i].dy *
                                                        width /
                                                        aspect -
                                                    12,
                                                child: GestureDetector(
                                                  onPanStart:
                                                      (_) =>
                                                          controller.flow
                                                              .snapshot(),
                                                  onPanUpdate: (d) {
                                                    final rect =
                                                        List<double>.of(
                                                          image.crop,
                                                        );
                                                    final right =
                                                            rect[0] + rect[2],
                                                        bottom =
                                                            rect[1] + rect[3];
                                                    if ([0, 6, 7].contains(i)) {
                                                      rect[0] = (rect[0] +
                                                              d.delta.dx /
                                                                  width)
                                                          .clamp(
                                                            0,
                                                            right - .05,
                                                          );
                                                      rect[2] = right - rect[0];
                                                    }
                                                    if ([2, 3, 4].contains(i)) {
                                                      rect[2] = (rect[2] +
                                                              d.delta.dx /
                                                                  width)
                                                          .clamp(
                                                            .05,
                                                            1 - rect[0],
                                                          );
                                                    }
                                                    if ([0, 1, 2].contains(i)) {
                                                      rect[1] = (rect[1] +
                                                              d.delta.dy /
                                                                  (width /
                                                                      aspect))
                                                          .clamp(
                                                            0,
                                                            bottom - .05,
                                                          );
                                                      rect[3] =
                                                          bottom - rect[1];
                                                    }
                                                    if ([4, 5, 6].contains(i)) {
                                                      rect[3] = (rect[3] +
                                                              d.delta.dy /
                                                                  (width /
                                                                      aspect))
                                                          .clamp(
                                                            .05,
                                                            1 - rect[1],
                                                          );
                                                    }
                                                    controller.ratio.value =
                                                        'Free';
                                                    controller.setCrop(
                                                      rect,
                                                      history: false,
                                                    );
                                                  },
                                                  child: Container(
                                                    width: 24,
                                                    height: 24,
                                                    alignment: Alignment.center,
                                                    child: Container(
                                                      width: 10,
                                                      height: 10,
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        border: Border.all(
                                                          color: AppTheme.teal,
                                                          width: 2,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                      ),
                    ),
                    if (image != null)
                      SizedBox(
                        height: 76,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: controller.flow.p.images.length,
                          itemBuilder:
                              (_, i) => GestureDetector(
                                onTap: () => controller.selected.value = i,
                                child: Container(
                                  width: 68,
                                  margin: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color:
                                          controller.selected.value == i
                                              ? AppTheme.teal
                                              : Colors.transparent,
                                      width: 2,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.file(
                                      File(controller.flow.p.images[i].path),
                                      fit: BoxFit.cover,
                                      cacheWidth: 140,
                                    ),
                                  ),
                                ),
                              ),
                        ),
                      ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          for (final label in [
                            'Free',
                            '16:9',
                            '4:3',
                            '1:1',
                            'Landscape',
                            'Portrait',
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(label),
                                selected: controller.ratio.value == label,
                                onSelected: (_) => controller.setRatio(label),
                              ),
                            ),
                        ],
                      ),
                    ),
                    SwitchListTile(
                      title: const Text('Apply crop to all images'),
                      value: controller.applyAll.value,
                      onChanged: (v) => controller.applyAll.value = v,
                    ),
                  ],
                );
              }),
            ),
          ),
    ),
    bottom: Padding(
      padding: const EdgeInsets.all(16),
      child: Obx(() {
        controller.flow.revision.value;
        return FilledButton(
          onPressed:
              controller.flow.p.images.isEmpty
                  ? null
                  : () => controller.flow.go(1),
          child: const Text('Next: Data'),
        );
      }),
    ),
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
    final path =
        Path()
          ..addRect(Offset.zero & size)
          ..addRect(rect)
          ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, Paint()..color = Colors.black.withValues(alpha: .45));
    canvas.drawRect(
      rect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(
        Offset(rect.left + rect.width * i / 3, rect.top),
        Offset(rect.left + rect.width * i / 3, rect.bottom),
        Paint()..color = Colors.white54,
      );
      canvas.drawLine(
        Offset(rect.left, rect.top + rect.height * i / 3),
        Offset(rect.right, rect.top + rect.height * i / 3),
        Paint()..color = Colors.white54,
      );
    }
  }

  @override
  bool shouldRepaint(CropOverlay oldDelegate) => true;
}
