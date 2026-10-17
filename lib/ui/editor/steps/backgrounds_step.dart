import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../bloc/crop/crop_controller.dart';
import '../../../bloc/project/project_controller.dart';
import '../../../data/models/background_image_model.dart';
import '../../../data/models/certificate_project.dart';
import '../../../data/models/crop_data.dart';
import '../../../render/certificate_painter.dart';

class BackgroundsStep extends GetView<ProjectController> {
  const BackgroundsStep({super.key});

  @override
  Widget build(BuildContext context) {
    final crop = Get.find<CropController>();
    return Obx(() {
      final project = controller.value;
      final current =
          project.backgrounds.firstWhereOrNull((item) => item.selected) ??
          (project.backgrounds.isEmpty ? null : project.backgrounds.first);

      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: controller.uploadBackgrounds,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: const Text('Upload backgrounds'),
              ),
              SegmentedButton<BackgroundPairingMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: BackgroundPairingMode.orderRepeating,
                    label: Text('In order'),
                  ),
                  ButtonSegment(
                    value: BackgroundPairingMode.oneForAll,
                    label: Text('One image'),
                  ),
                  ButtonSegment(
                    value: BackgroundPairingMode.byColumn,
                    label: Text('By column'),
                  ),
                ],
                selected: {project.pairingMode},
                onSelectionChanged:
                    (value) => controller.setPairingMode(value.first),
              ),
              if (project.pairingMode == BackgroundPairingMode.byColumn) ...[
                const SizedBox(width: 4),
                DropdownButton<String>(
                  value:
                      controller.headers.contains(project.pairingColumn)
                          ? project.pairingColumn
                          : (controller.headers.firstOrNull ?? 'Bg'),
                  hint: const Text('Pairing Column'),
                  items: [
                    if (controller.headers.isEmpty)
                      const DropdownMenuItem(
                        value: 'Bg',
                        child: Text('Bg (No data columns)'),
                      ),
                    for (final header in controller.headers)
                      DropdownMenuItem(value: header, child: Text(header)),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      controller.setPairingColumn(val);
                    }
                  },
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 106,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: project.backgrounds.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final background = project.backgrounds[index];
                final isCurrent = current?.id == background.id;
                return _BackgroundThumb(
                  background: background,
                  isCurrent: isCurrent,
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          if (current == null)
            const _EmptyBackgrounds()
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth > 880;
                final preview = _InteractiveCropBox(background: current);
                final controls = _CropControls(background: current);
                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: preview),
                      const SizedBox(width: 16),
                      SizedBox(width: 340, child: controls),
                    ],
                  );
                }
                return Column(
                  children: [preview, const SizedBox(height: 14), controls],
                );
              },
            ),
          const SizedBox(height: 12),
          Obx(
            () => SwitchListTile.adaptive(
              value: crop.applyToSelected.value,
              onChanged: (value) => crop.applyToSelected.value = value,
              title: const Text('Apply crop to all selected images'),
              subtitle: const Text(
                'When enabled, changes to crop and effects update all selected thumbnails live.',
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              FilledButton.icon(
                onPressed: () => controller.setStep(ProjectStep.data),
                icon: const Icon(Icons.arrow_forward),
                label: const Text('Next: Add Data'),
              ),
            ],
          ),
        ],
      );
    });
  }
}

class _BackgroundThumb extends GetView<ProjectController> {
  const _BackgroundThumb({
    required this.background,
    required this.isCurrent,
  });

  final BackgroundImageModel background;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 124,
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color:
                isCurrent
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.outlineVariant,
            width: isCurrent ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            // Selecting/activating this background for editor
            controller.toggleBackground(background.id, true);
          },
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: CustomPaint(
                    painter: CertificatePainter(
                      project: controller.value.copyWith(
                        backgrounds: [background.copyWith(selected: true)],
                      ),
                      pageIndex: 0,
                      images: controller.images,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 4,
                top: 4,
                child: Checkbox(
                  value: background.selected,
                  onChanged: (value) {
                    controller.toggleBackground(
                      background.id,
                      value ?? false,
                    );
                  },
                ),
              ),
              Positioned(
                right: 4,
                top: 4,
                child: IconButton(
                  iconSize: 18,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  tooltip: 'Delete background',
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () => controller.deleteBackground(background.id),
                ),
              ),
              Positioned(
                left: 8,
                right: 8,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: .6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    background.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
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

enum _CropHandleType {
  none,
  inside,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  top,
  bottom,
  left,
  right,
}

class _InteractiveCropBox extends StatefulWidget {
  const _InteractiveCropBox({required this.background});

  final BackgroundImageModel background;

  @override
  State<_InteractiveCropBox> createState() => _InteractiveCropBoxState();
}

class _InteractiveCropBoxState extends State<_InteractiveCropBox> {
  _CropHandleType _activeHandle = _CropHandleType.none;
  Rect? _imageRect;

  CropController get crop => Get.find<CropController>();
  ProjectController get project => Get.find<ProjectController>();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final bgPath = widget.background.path;
      final image = bgPath == null ? null : project.images[bgPath];

      return Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        elevation: 2,
        child: Container(
          height: 250,
          color: const Color(0xFF1E1E1E),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (image == null) {
                return const Center(
                  child: SizedBox(
                    width: 32,
                    height: 32,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                );
              }

              final containerW = constraints.maxWidth;
              final containerH = constraints.maxHeight;
              final imgAspect = image.width / image.height;
              final boxAspect = containerW / containerH;

              double rw, rh;
              if (imgAspect > boxAspect) {
                rw = containerW;
                rh = containerW / imgAspect;
              } else {
                rh = containerH;
                rw = containerH * imgAspect;
              }
              final rleft = (containerW - rw) / 2;
              final rtop = (containerH - rh) / 2;
              _imageRect = Rect.fromLTWH(rleft, rtop, rw, rh);

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (details) => _onPanStart(details.localPosition),
                onPanUpdate: (details) => _onPanUpdate(details.delta, image),
                onPanEnd: (_) => _activeHandle = _CropHandleType.none,
                child: CustomPaint(
                  size: Size(containerW, containerH),
                  painter: _DraggableCropPainter(
                    image: image,
                    imageRect: _imageRect!,
                    crop: widget.background.crop,
                    flipX: widget.background.flipX,
                    flipY: widget.background.flipY,
                    effect: widget.background.effect,
                  ),
                ),
              );
            },
          ),
        ),
      );
    });
  }

  void _onPanStart(Offset localPos) {
    if (_imageRect == null) return;
    final imgR = _imageRect!;
    final cropData = widget.background.crop;
    final cropScreen = Rect.fromLTRB(
      imgR.left + cropData.left * imgR.width,
      imgR.top + cropData.top * imgR.height,
      imgR.left + cropData.right * imgR.width,
      imgR.top + cropData.bottom * imgR.height,
    );

    const handleRadius = 26.0;
    if ((localPos - cropScreen.topLeft).distance <= handleRadius) {
      _activeHandle = _CropHandleType.topLeft;
    } else if ((localPos - cropScreen.topRight).distance <= handleRadius) {
      _activeHandle = _CropHandleType.topRight;
    } else if ((localPos - cropScreen.bottomLeft).distance <= handleRadius) {
      _activeHandle = _CropHandleType.bottomLeft;
    } else if ((localPos - cropScreen.bottomRight).distance <= handleRadius) {
      _activeHandle = _CropHandleType.bottomRight;
    } else if ((localPos.dy - cropScreen.top).abs() <= 16 &&
        localPos.dx >= cropScreen.left &&
        localPos.dx <= cropScreen.right) {
      _activeHandle = _CropHandleType.top;
    } else if ((localPos.dy - cropScreen.bottom).abs() <= 16 &&
        localPos.dx >= cropScreen.left &&
        localPos.dx <= cropScreen.right) {
      _activeHandle = _CropHandleType.bottom;
    } else if ((localPos.dx - cropScreen.left).abs() <= 16 &&
        localPos.dy >= cropScreen.top &&
        localPos.dy <= cropScreen.bottom) {
      _activeHandle = _CropHandleType.left;
    } else if ((localPos.dx - cropScreen.right).abs() <= 16 &&
        localPos.dy >= cropScreen.top &&
        localPos.dy <= cropScreen.bottom) {
      _activeHandle = _CropHandleType.right;
    } else if (cropScreen.contains(localPos)) {
      _activeHandle = _CropHandleType.inside;
    } else {
      _activeHandle = _CropHandleType.none;
    }
  }

  void _onPanUpdate(Offset delta, ui.Image image) {
    if (_activeHandle == _CropHandleType.none || _imageRect == null) return;
    final imgR = _imageRect!;
    final ndx = delta.dx / imgR.width;
    final ndy = delta.dy / imgR.height;
    final currentCrop = widget.background.crop;
    final nativeAspect = image.width / image.height;
    final preset = crop.currentPreset.value;
    final ratio = crop.ratioForPreset(preset, nativeAspect: nativeAspect);

    if (_activeHandle == _CropHandleType.inside) {
      final w = currentCrop.right - currentCrop.left;
      final h = currentCrop.bottom - currentCrop.top;
      final newL = (currentCrop.left + ndx).clamp(0.0, 1.0 - w);
      final newT = (currentCrop.top + ndy).clamp(0.0, 1.0 - h);
      crop.updateCrop(
        widget.background,
        currentCrop.copyWith(
          left: newL,
          top: newT,
          right: newL + w,
          bottom: newT + h,
        ),
      );
      return;
    }

    var l = currentCrop.left;
    var t = currentCrop.top;
    var r = currentCrop.right;
    var b = currentCrop.bottom;

    if (ratio == null) {
      // Freeform crop
      switch (_activeHandle) {
        case _CropHandleType.topLeft:
          l = (l + ndx).clamp(0.0, r - 0.05);
          t = (t + ndy).clamp(0.0, b - 0.05);
        case _CropHandleType.topRight:
          r = (r + ndx).clamp(l + 0.05, 1.0);
          t = (t + ndy).clamp(0.0, b - 0.05);
        case _CropHandleType.bottomLeft:
          l = (l + ndx).clamp(0.0, r - 0.05);
          b = (b + ndy).clamp(t + 0.05, 1.0);
        case _CropHandleType.bottomRight:
          r = (r + ndx).clamp(l + 0.05, 1.0);
          b = (b + ndy).clamp(t + 0.05, 1.0);
        case _CropHandleType.top:
          t = (t + ndy).clamp(0.0, b - 0.05);
        case _CropHandleType.bottom:
          b = (b + ndy).clamp(t + 0.05, 1.0);
        case _CropHandleType.left:
          l = (l + ndx).clamp(0.0, r - 0.05);
        case _CropHandleType.right:
          r = (r + ndx).clamp(l + 0.05, 1.0);
        case _CropHandleType.none:
        case _CropHandleType.inside:
          break;
      }
    } else {
      // Constrained ratio crop
      final normRatio = ratio / nativeAspect;
      switch (_activeHandle) {
        case _CropHandleType.bottomRight:
          r = (r + ndx).clamp(l + 0.05, 1.0);
          final maxH = 1.0 - t;
          var newH = (r - l) / normRatio;
          if (newH > maxH) {
            newH = maxH;
            r = l + newH * normRatio;
          }
          b = t + newH;
        case _CropHandleType.bottomLeft:
          l = (l + ndx).clamp(0.0, r - 0.05);
          final maxH = 1.0 - t;
          var newH = (r - l) / normRatio;
          if (newH > maxH) {
            newH = maxH;
            l = r - newH * normRatio;
          }
          b = t + newH;
        case _CropHandleType.topRight:
          r = (r + ndx).clamp(l + 0.05, 1.0);
          final maxH = b;
          var newH = (r - l) / normRatio;
          if (newH > maxH) {
            newH = maxH;
            r = l + newH * normRatio;
          }
          t = b - newH;
        case _CropHandleType.topLeft:
          l = (l + ndx).clamp(0.0, r - 0.05);
          final maxH = b;
          var newH = (r - l) / normRatio;
          if (newH > maxH) {
            newH = maxH;
            l = r - newH * normRatio;
          }
          t = b - newH;
        case _CropHandleType.right:
          r = (r + ndx).clamp(l + 0.05, 1.0);
          final desiredH = (r - l) / normRatio;
          final center = (t + b) / 2;
          t = (center - desiredH / 2).clamp(0.0, 1.0 - desiredH);
          b = t + desiredH;
        case _CropHandleType.left:
          l = (l + ndx).clamp(0.0, r - 0.05);
          final desiredH = (r - l) / normRatio;
          final center = (t + b) / 2;
          t = (center - desiredH / 2).clamp(0.0, 1.0 - desiredH);
          b = t + desiredH;
        case _CropHandleType.bottom:
          b = (b + ndy).clamp(t + 0.05, 1.0);
          final desiredW = (b - t) * normRatio;
          final center = (l + r) / 2;
          l = (center - desiredW / 2).clamp(0.0, 1.0 - desiredW);
          r = l + desiredW;
        case _CropHandleType.top:
          t = (t + ndy).clamp(0.0, b - 0.05);
          final desiredW = (b - t) * normRatio;
          final center = (l + r) / 2;
          l = (center - desiredW / 2).clamp(0.0, 1.0 - desiredW);
          r = l + desiredW;
        case _CropHandleType.none:
        case _CropHandleType.inside:
          break;
      }
    }

    crop.updateCrop(
      widget.background,
      currentCrop.copyWith(
        left: l.clamp(0.0, 1.0),
        top: t.clamp(0.0, 1.0),
        right: r.clamp(0.0, 1.0),
        bottom: b.clamp(0.0, 1.0),
      ),
    );
  }
}

class _DraggableCropPainter extends CustomPainter {
  _DraggableCropPainter({
    required this.image,
    required this.imageRect,
    required this.crop,
    required this.flipX,
    required this.flipY,
    required this.effect,
  });

  final ui.Image image;
  final Rect imageRect;
  final CropData crop;
  final bool flipX;
  final bool flipY;
  final ImageEffect effect;

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Draw full original image fitted in imageRect
    canvas.save();
    if (flipX || flipY) {
      canvas.translate(
        flipX ? imageRect.left + imageRect.width : imageRect.left,
        flipY ? imageRect.top + imageRect.height : imageRect.top,
      );
      canvas.scale(flipX ? -1 : 1, flipY ? -1 : 1);
      canvas.translate(-imageRect.left, -imageRect.top);
    }
    final fullSrc = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final basePaint = Paint();
    _applyEffect(basePaint);
    canvas.drawImageRect(image, fullSrc, imageRect, basePaint);
    canvas.restore();

    // 2. Dimmed Ghost: overlay a dark scrim over the entire imageRect
    canvas.drawRect(imageRect, Paint()..color = const Color(0x99000000));

    // 3. Crisp interior: draw the cropped portion of the image with full brightness
    final cropScreen = Rect.fromLTRB(
      imageRect.left + crop.left * imageRect.width,
      imageRect.top + crop.top * imageRect.height,
      imageRect.left + crop.right * imageRect.width,
      imageRect.top + crop.bottom * imageRect.height,
    );

    canvas.save();
    canvas.clipRect(cropScreen);
    if (flipX || flipY) {
      canvas.translate(
        flipX ? imageRect.left + imageRect.width : imageRect.left,
        flipY ? imageRect.top + imageRect.height : imageRect.top,
      );
      canvas.scale(flipX ? -1 : 1, flipY ? -1 : 1);
      canvas.translate(-imageRect.left, -imageRect.top);
    }
    canvas.drawImageRect(image, fullSrc, imageRect, basePaint);
    canvas.restore();

    // 4. Rule-of-thirds grid lines inside cropScreen
    final gridPaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: .45);

    for (var i = 1; i <= 2; i++) {
      final gx = cropScreen.left + cropScreen.width * i / 3;
      final gy = cropScreen.top + cropScreen.height * i / 3;
      canvas.drawLine(
        Offset(gx, cropScreen.top),
        Offset(gx, cropScreen.bottom),
        gridPaint,
      );
      canvas.drawLine(
        Offset(cropScreen.left, gy),
        Offset(cropScreen.right, gy),
        gridPaint,
      );
    }

    // 5. Border around cropScreen
    final borderPaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white;
    canvas.drawRect(cropScreen, borderPaint);

    // 6. Draw 8 Drag Handles
    final handlePaint =
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill;
    final handleBorder =
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;

    void drawCorner(Offset point) {
      canvas.drawCircle(point, 7, handlePaint);
      canvas.drawCircle(point, 7, handleBorder);
    }

    void drawEdge(Offset center, bool horizontal) {
      final rect =
          horizontal
              ? Rect.fromCenter(center: center, width: 22, height: 6)
              : Rect.fromCenter(center: center, width: 6, height: 22);
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(3));
      canvas.drawRRect(rrect, handlePaint);
      canvas.drawRRect(rrect, handleBorder);
    }

    // 4 Corners
    drawCorner(cropScreen.topLeft);
    drawCorner(cropScreen.topRight);
    drawCorner(cropScreen.bottomLeft);
    drawCorner(cropScreen.bottomRight);

    // 4 Edges
    drawEdge(cropScreen.topCenter, true);
    drawEdge(cropScreen.bottomCenter, true);
    drawEdge(cropScreen.centerLeft, false);
    drawEdge(cropScreen.centerRight, false);
  }

  void _applyEffect(Paint paint) {
    if (effect == ImageEffect.grayscale) {
      paint.colorFilter = const ColorFilter.matrix(<double>[
        .2126, .7152, .0722, 0, 0,
        .2126, .7152, .0722, 0, 0,
        .2126, .7152, .0722, 0, 0,
        0, 0, 0, 1, 0,
      ]);
    } else if (effect == ImageEffect.warm) {
      paint.colorFilter = const ColorFilter.mode(
        Color(0x22D97706),
        BlendMode.overlay,
      );
    } else if (effect == ImageEffect.cool) {
      paint.colorFilter = const ColorFilter.mode(
        Color(0x221D4ED8),
        BlendMode.overlay,
      );
    } else if (effect == ImageEffect.contrast) {
      paint.colorFilter = const ColorFilter.matrix(<double>[
        1.2, 0, 0, 0, -20,
        0, 1.2, 0, 0, -20,
        0, 0, 1.2, 0, -20,
        0, 0, 0, 1, 0,
      ]);
    }
  }

  @override
  bool shouldRepaint(covariant _DraggableCropPainter oldDelegate) {
    return oldDelegate.image != image ||
        oldDelegate.imageRect != imageRect ||
        oldDelegate.crop != crop ||
        oldDelegate.flipX != flipX ||
        oldDelegate.flipY != flipY ||
        oldDelegate.effect != effect;
  }
}

class _CropControls extends StatelessWidget {
  const _CropControls({required this.background});

  final BackgroundImageModel background;

  @override
  Widget build(BuildContext context) {
    final crop = Get.find<CropController>();
    final project = Get.find<ProjectController>();
    final image =
        background.path == null ? null : project.images[background.path!];
    final nativeAspect =
        image == null ? 1.414 : (image.width / image.height);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Crop & Image Tools',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text('Aspect Presets', style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 8),
            Obx(() {
              final active = crop.currentPreset.value;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final label in CropController.presets)
                    ChoiceChip(
                      label: Text(label),
                      selected: active == label,
                      onSelected: (_) {
                        crop.applyAspect(
                          background,
                          label,
                          nativeAspect: nativeAspect,
                        );
                      },
                    ),
                ],
              );
            }),
            const Divider(height: 24),
            Text('Orientation & Flip', style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    project.updateBackground(
                      background.copyWith(flipX: !background.flipX),
                      applyToSelected: crop.applyToSelected.value,
                    );
                  },
                  icon: const Icon(Icons.flip),
                  label: const Text('Flip Horizontal'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    project.updateBackground(
                      background.copyWith(flipY: !background.flipY),
                      applyToSelected: crop.applyToSelected.value,
                    );
                  },
                  icon: const Icon(Icons.flip_camera_android),
                  label: const Text('Flip Vertical'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<ImageEffect>(
              initialValue: background.effect,
              decoration: const InputDecoration(
                labelText: 'Visual Effect',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                for (final effect in ImageEffect.values)
                  DropdownMenuItem(
                    value: effect,
                    child: Text(effect.name.capitalizeFirst ?? effect.name),
                  ),
              ],
              onChanged: (value) {
                if (value != null) {
                  project.updateBackground(
                    background.copyWith(effect: value),
                    applyToSelected: crop.applyToSelected.value,
                  );
                }
              },
            ),
            const SizedBox(height: 14),
            Text('Nudge Crop Window', style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton.outlined(
                  tooltip: 'Nudge Left',
                  onPressed: () => crop.shift(background, -.02, 0),
                  icon: const Icon(Icons.arrow_back),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Nudge Right',
                  onPressed: () => crop.shift(background, .02, 0),
                  icon: const Icon(Icons.arrow_forward),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Nudge Up',
                  onPressed: () => crop.shift(background, 0, -.02),
                  icon: const Icon(Icons.arrow_upward),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Nudge Down',
                  onPressed: () => crop.shift(background, 0, .02),
                  icon: const Icon(Icons.arrow_downward),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyBackgrounds extends StatelessWidget {
  const _EmptyBackgrounds();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.image_search, size: 48, color: Colors.grey),
              const SizedBox(height: 12),
              Text(
                'No backgrounds uploaded yet',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              const Text(
                'Upload one or more certificate background images to start cropping and customizing.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
