import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import '../../core/widgets/app_sheet.dart';
import '../../domain/entities/project.dart';
import '../../domain/entities/element_geometry.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/canvas_handle.dart';
import 'editor_controller.dart';

const selectionAccent = CanvasSelectionStyle.accent;

/// Screen-space controls: their 36px touch targets never shrink with canvas zoom.
/// This widget is used for every layer type and is never part of the renderer.
class ElementSelectionOverlay extends StatelessWidget {
  const ElementSelectionOverlay({
    super.key,
    required this.controller,
    required this.layer,
    required this.canvas,
    required this.viewport,
    required this.toScreen,
    required this.toCanvas,
    required this.cropping,
  });
  final EditorController controller;
  final LayerModel layer;
  final Size canvas, viewport;
  final Offset Function(Offset) toScreen, toCanvas;
  final bool cropping;
  @override
  Widget build(BuildContext context) {
    final center = toScreen(ElementGeometry.rect(layer, canvas).center);
    final topLeft = toScreen(
      ElementGeometry.handle(layer, canvas, ElementHandle.topLeft),
    );
    final topRight = toScreen(
      ElementGeometry.handle(layer, canvas, ElementHandle.topRight),
    );
    final bottomLeft = toScreen(
      ElementGeometry.handle(layer, canvas, ElementHandle.bottomLeft),
    );
    final actualWidth = (topRight - topLeft).distance,
        actualHeight = (bottomLeft - topLeft).distance;
    final width = actualWidth, height = actualHeight;
    final isShortOrSmall =
        width < 140 || height < 60 || math.max(width, height) < 110;
    final handles = {
      for (final h in ElementHandle.values)
        h: toScreen(ElementGeometry.handle(layer, canvas, h)),
    };
    final corners = [
      handles[ElementHandle.topLeft]!,
      handles[ElementHandle.topRight]!,
      handles[ElementHandle.bottomRight]!,
      handles[ElementHandle.bottomLeft]!,
    ];
    const hitSize = 44.0;
    final bottom = handles[ElementHandle.bottom]!;
    final axis = bottom - center;
    final rotation =
        bottom +
        (axis.distance < .01 ? const Offset(0, 30) : axis / axis.distance * 30);
    final left = corners.map((p) => p.dx).reduce(math.min),
        right = corners.map((p) => p.dx).reduce(math.max),
        top = corners.map((p) => p.dy).reduce(math.min),
        low = corners.map((p) => p.dy).reduce(math.max);
    final toolbarWidth = math.min(
      layer.locked ? 132.0 : 176.0,
      viewport.width - 16,
    );
    var toolbarTop = top - 54;
    if (toolbarTop < 8) {
      toolbarTop = low + 54;
    }
    toolbarTop = toolbarTop.clamp(8.0, math.max(8.0, viewport.height - 48));
    final toolbarLeft = ((left + right - toolbarWidth) / 2).clamp(
      8.0,
      math.max(8.0, viewport.width - toolbarWidth - 8),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _SelectionOutline(corners, cropping, layer.locked),
            ),
          ),
        ),
        for (final entry in handles.entries)
          if (!controller.editingText.value && !layer.locked)
            Positioned(
              left: entry.value.dx - hitSize / 2,
              top: entry.value.dy - hitSize / 2,
              width: hitSize,
              height: hitSize,
              child: _HandleHitRegion(
                excluded:
                    layer.type == 'text' && width > 12 && height > 12
                        ? (Path()..addPolygon([
                          for (final x in [
                            const Offset(-1, -1),
                            const Offset(1, -1),
                            const Offset(1, 1),
                            const Offset(-1, 1),
                          ])
                            center +
                                ElementGeometry.rotate(
                                  Offset(
                                    x.dx * (width - 12) / 2,
                                    x.dy * (height - 12) / 2,
                                  ),
                                  layer.angle,
                                ) -
                                entry.value +
                                const Offset(22, 22),
                        ], true))
                        : Path(),
                child: _TransformControl(
                  key: ValueKey('resize-${entry.key.name}'),
                  controller: controller,
                  layer: layer,
                  canvas: canvas,
                  toCanvas: toCanvas,
                  handle: entry.key,
                  cropping: cropping,
                ),
              ),
            ),
        if (!cropping && !controller.editingText.value)
          Positioned(
            left: rotation.dx - 18,
            top: rotation.dy - 18,
            width: 36,
            height: 36,
            child: _TransformControl(
              key: const ValueKey('rotation-handle'),
              controller: controller,
              layer: layer,
              canvas: canvas,
              toCanvas: toCanvas,
            ),
          ),
        if (!cropping &&
            !controller.editingText.value &&
            !layer.locked &&
            isShortOrSmall)
          Positioned(
            left: (rotation.dx + 22).clamp(
              0.0,
              math.max(0.0, viewport.width - 36),
            ),
            top: (rotation.dy - 18).clamp(
              0.0,
              math.max(0.0, viewport.height - 36),
            ),
            width: 36,
            height: 36,
            child: _MoveControl(
              controller: controller,
              layer: layer,
              canvas: canvas,
              toCanvas: toCanvas,
            ),
          ),
        if (!cropping && !controller.editingText.value)
          Positioned(
            left: toolbarLeft.toDouble(),
            top: toolbarTop,
            width: toolbarWidth,
            height: 40,
            child: Material(
              key: const ValueKey('floating-element-toolbar'),
              color: Theme.of(context).colorScheme.surface,
              elevation: 2,
              shadowColor: Colors.black26,
              borderRadius: BorderRadius.circular(12),
              child: Row(
                children: [
                  Expanded(
                    child: IconButton(
                      tooltip: 'Duplicate element',
                      onPressed: controller.duplicate,
                      icon: const AppIcon('copy', size: 20),
                    ),
                  ),
                  Expanded(
                    child: IconButton(
                      tooltip: layer.locked ? 'Unlock element' : 'Lock element',
                      onPressed:
                          () => controller.edit(
                            (l) => l.locked = !l.locked,
                            allowLocked: true,
                          ),
                      icon: AppIcon(layer.locked ? 'unlock' : 'lock', size: 20),
                    ),
                  ),
                  if (!layer.locked)
                    Expanded(
                      child: IconButton(
                        tooltip: 'Delete element',
                        onPressed: controller.delete,
                        icon: const AppIcon('delete', size: 20),
                      ),
                    ),
                  Expanded(
                    child: IconButton(
                      tooltip: 'More element options',
                      onPressed: () => _more(context),
                      icon: const AppIcon('more', size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  void _more(BuildContext context) {
    showAppSheet(
      'Element options',
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (layer.type == 'text' && !layer.locked)
            _option(
              'text',
              'Edit text',
              'Type directly on your design',
              controller.beginTextEdit,
            ),
          _option(
            'copy',
            'Duplicate',
            'Create another copy',
            controller.duplicate,
          ),
          _option(
            layer.locked ? 'unlock' : 'lock',
            layer.locked ? 'Unlock element' : 'Lock element',
            layer.locked
                ? 'Enable movement and editing'
                : 'Keep this element in place',
            () =>
                controller.edit((l) => l.locked = !l.locked, allowLocked: true),
          ),
          if (!layer.locked) ...[
            _option(
              'redo',
              'Reset rotation',
              'Return to 0°',
              () => controller.edit((l) => l.angle = 0),
            ),
            _option(
              'more',
              'Layers',
              'Adjust the stacking order',
              () => controller.showPanel('layers'),
            ),
            _option(
              'fit',
              'Position',
              'Align and position on the canvas',
              () => controller.showPanel('position'),
            ),
            if (layer.isArtwork && layer.type != 'qr')
              _option(
                'fit',
                layer.preserveAspect
                    ? 'Allow freeform corners'
                    : 'Keep corner proportions',
                'Resize behavior',
                controller.toggleImageProportions,
              ),
            const Divider(height: 20),
            _option(
              'delete',
              'Delete element',
              'Remove from this design',
              controller.delete,
              destructive: true,
            ),
          ],
        ],
      ),
    );
  }

  Widget _option(
    String icon,
    String title,
    String subtitle,
    VoidCallback action, {
    bool destructive = false,
  }) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    leading: Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color:
            destructive
                ? Get.theme.colorScheme.errorContainer
                : Get.theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: AppIcon(
          icon,
          color: destructive ? Get.theme.colorScheme.error : null,
          size: 20,
        ),
      ),
    ),
    title: Text(
      title,
      style: TextStyle(
        fontWeight: FontWeight.w600,
        color: destructive ? Get.theme.colorScheme.error : null,
      ),
    ),
    subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
    trailing: const AppIcon('next', size: 16),
    onTap: () {
      Get.back();
      action();
    },
  );
}

class _TransformControl extends StatefulWidget {
  const _TransformControl({
    super.key,
    required this.controller,
    required this.layer,
    required this.canvas,
    required this.toCanvas,
    this.handle,
    this.cropping = false,
  });
  final EditorController controller;
  final LayerModel layer;
  final Size canvas;
  final Offset Function(Offset) toCanvas;
  final ElementHandle? handle;
  final bool cropping;
  @override
  State<_TransformControl> createState() => _TransformControlState();
}

class _TransformControlState extends State<_TransformControl> {
  LayerModel? start;
  Offset? point;
  void update(Offset global) {
    final original = start, initial = point;
    if (original == null ||
        initial == null ||
        widget.controller.activePointers.length > 1) {
      return;
    }
    final current = widget.toCanvas(global);
    if (widget.cropping) {
      final delta = ElementGeometry.rotate(current - initial, -original.angle);
      final box = ElementGeometry.rect(original, widget.canvas);
      widget.controller.previewCrop(
        ImageCropGeometry.resize(
          original.crop,
          widget.handle!,
          Offset(delta.dx / box.width, delta.dy / box.height),
        ),
      );
    } else {
      widget.controller.updateTransform(
        widget.handle == null
            ? ElementGeometry.rotation(
              original,
              initial,
              current,
              widget.canvas,
            )
            : ElementGeometry.resize(
              original,
              widget.handle!,
              current - initial,
              widget.canvas,
            ),
        resizeHandle: widget.handle,
        canvas: widget.canvas,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.layer.locked;
    return Semantics(
      label:
          widget.handle == null
              ? 'Rotate element'
              : 'Resize ${widget.handle!.name}',
      button: true,
      enabled: !disabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanDown:
            disabled
                ? null
                : (d) {
                  start = widget.layer.copy();
                  point = widget.toCanvas(d.globalPosition);
                },
        onPanStart:
            disabled
                ? null
                : (d) {
                  if (widget.cropping || widget.controller.beginTransform()) {
                    update(d.globalPosition);
                  }
                },
        onPanUpdate: disabled ? null : (d) => update(d.globalPosition),
        onPanEnd:
            disabled
                ? null
                : (_) {
                  widget.controller.endTransform();
                  start = null;
                  point = null;
                },
        onPanCancel: () {
          widget.controller.endTransform();
          start = null;
          point = null;
        },
        child: CanvasHandleKnob(
          rotation: widget.handle == null,
          disabled: disabled,
        ),
      ),
    );
  }
}

class _SelectionOutline extends CustomPainter {
  _SelectionOutline(this.corners, this.cropping, this.locked);
  final List<Offset> corners;
  final bool cropping, locked;
  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = selectionAccent.withValues(alpha: locked ? .55 : 1)
          ..strokeWidth = 1.3
          ..style = PaintingStyle.stroke;
    canvas.drawPath(Path()..addPolygon(corners, true), paint);
    if (cropping) {
      paint.color = Colors.white70;
      for (var n = 1; n < 3; n++) {
        canvas.drawLine(
          Offset.lerp(corners[0], corners[1], n / 3)!,
          Offset.lerp(corners[3], corners[2], n / 3)!,
          paint,
        );
        canvas.drawLine(
          Offset.lerp(corners[0], corners[3], n / 3)!,
          Offset.lerp(corners[1], corners[2], n / 3)!,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SelectionOutline old) => true;
}

class _MoveControl extends StatefulWidget {
  const _MoveControl({
    required this.controller,
    required this.layer,
    required this.canvas,
    required this.toCanvas,
  });
  final EditorController controller;
  final LayerModel layer;
  final Size canvas;
  final Offset Function(Offset) toCanvas;
  @override
  State<_MoveControl> createState() => _MoveControlState();
}

class _MoveControlState extends State<_MoveControl> {
  LayerModel? start;
  Offset? point;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Move element',
    child: GestureDetector(
      key: const ValueKey('move-handle'),
      behavior: HitTestBehavior.opaque,
      onPanDown: (d) {
        start = widget.layer.copy();
        point = widget.toCanvas(d.globalPosition);
      },
      onPanStart: (d) {
        if (!widget.controller.beginTransform()) {
          start = null;
        }
        if (start != null && point != null) {
          widget.controller.move(
            widget.toCanvas(d.globalPosition) - point!,
            widget.canvas,
            start: start,
          );
        }
      },
      onPanUpdate: (d) {
        if (start != null && point != null) {
          widget.controller.move(
            widget.toCanvas(d.globalPosition) - point!,
            widget.canvas,
            start: start,
          );
        }
      },
      onPanEnd: (_) => widget.controller.endTransform(),
      onPanCancel: widget.controller.endTransform,
      child: Center(
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: CanvasSelectionStyle.accent,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x4000a884),
                blurRadius: 7,
                spreadRadius: 3,
              ),
              BoxShadow(
                color: Colors.black26,
                blurRadius: 3,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: const Center(
            child: AppIcon('move', size: 16, color: Colors.white),
          ),
        ),
      ),
    ),
  );
}

/// Keep the text center available to the workspace drag/pinch recognizer while
/// retaining full-sized outward touch targets for the resize knobs.
class _HandleHitRegion extends SingleChildRenderObjectWidget {
  const _HandleHitRegion({required this.excluded, required super.child});
  final Path excluded;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _HandleHitBox(excluded);
  @override
  void updateRenderObject(BuildContext context, _HandleHitBox renderObject) {
    renderObject.excluded = excluded;
  }
}

class _HandleHitBox extends RenderProxyBox {
  _HandleHitBox(this.excluded);
  Path excluded;
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      !excluded.contains(position) && super.hitTest(result, position: position);
}
