import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'editor_controller.dart';
import 'editor_toolbar.dart';
import '../../core/widgets/flow_scaffold.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/feedback.dart';
import '../../data/services/certificate_renderer.dart';
import '../../domain/entities/project.dart';

class EditorView extends GetView<EditorController> {
  const EditorView({super.key});
  @override
  Widget build(BuildContext context) => Obx(
    () => PopScope(
      canPop: controller.selectedLayer.value == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          controller.select(null);
        }
      },
      child: FlowScaffold(
        title: 'Design certificate',
        body: LayoutBuilder(
          builder:
              (context, constraints) => SingleChildScrollView(
                child: SizedBox(
                  height: math.max(360, constraints.maxHeight),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 54,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Obx(
                            () => Row(
                              children: [
                                IconButton(
                                  tooltip: 'Undo',
                                  onPressed: () {
                                    controller.flow.undo();
                                    controller.refreshSelected();
                                  },
                                  icon: const AppIcon('undo'),
                                ),
                                IconButton(
                                  tooltip: 'Redo',
                                  onPressed: () {
                                    controller.flow.redo();
                                    controller.refreshSelected();
                                  },
                                  icon: const AppIcon('redo'),
                                ),
                                PopupMenuButton<double>(
                                  onSelected: controller.setZoom,
                                  itemBuilder:
                                      (_) => [
                                        for (final z in [.5, 1.0, 2.0])
                                          PopupMenuItem(
                                            value: z,
                                            child: Text(
                                              '${(z * 100).round()}%',
                                            ),
                                          ),
                                        const PopupMenuItem(
                                          value: 1,
                                          child: Text('Fit'),
                                        ),
                                      ],
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    child: Text(
                                      '${(controller.zoom.value * 100).round()}%',
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Fit to screen',
                                  onPressed: () => controller.setZoom(1),
                                  icon: const AppIcon('fit'),
                                ),
                                const SizedBox(width: 6),
                                SegmentedButton<bool>(
                                  showSelectedIcon: false,
                                  segments: const [
                                    ButtonSegment(
                                      value: false,
                                      label: Text('All pages'),
                                    ),
                                    ButtonSegment(
                                      value: true,
                                      label: Text('This page'),
                                    ),
                                  ],
                                  selected: {controller.flow.pageOnly.value},
                                  onSelectionChanged: (s) {
                                    controller.flow.pageOnly.value = s.first;
                                    controller.refreshSelected();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Obx(() {
                          controller.flow.revision.value;
                          final p = controller.flow.p;
                          return LayoutBuilder(
                            builder: (context, c) {
                              final width = math
                                  .min(
                                    c.maxWidth - 32,
                                    (c.maxHeight - 40) * p.ratio,
                                  )
                                  .clamp(20.0, double.infinity);
                              final size = Size(width, width / p.ratio);
                              return Container(
                                color: AppTheme.canvas,
                                child: GestureDetector(
                                  onDoubleTap: () => controller.setZoom(1),
                                  child: CertificateViewport(
                                    controller: controller,
                                    canvasSize: size,
                                    viewportSize: Size(c.maxWidth, c.maxHeight),
                                    child: CanvasPointerCenter(
                                      controller: controller,
                                      child: SizedBox(
                                        width: size.width,
                                        height: size.height,
                                        child: Obx(() {
                                          controller.flow.revision.value;
                                          controller.images.length;
                                          final selected =
                                              controller.selectedLayer.value;
                                          return GestureDetector(
                                            onTap:
                                                () => controller.select(null),
                                            child: Stack(
                                              clipBehavior: Clip.none,
                                              children: [
                                                Positioned.fill(
                                                  child: RepaintBoundary(
                                                    child: CustomPaint(
                                                      painter:
                                                          CertificatePainter(
                                                            project:
                                                                controller
                                                                    .flow
                                                                    .p,
                                                            master:
                                                                !controller
                                                                    .flow
                                                                    .pageOnly
                                                                    .value,
                                                            row:
                                                                controller
                                                                    .flow
                                                                    .recipient,
                                                            index:
                                                                controller
                                                                    .flow
                                                                    .page
                                                                    .value,
                                                            images:
                                                                controller
                                                                    .images,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                                for (final layer
                                                    in controller
                                                        .flow
                                                        .visibleLayers)
                                                  LayerSelection(
                                                    layer: layer,
                                                    selected:
                                                        selected?.id ==
                                                        layer.id,
                                                    size: size,
                                                    controller: controller,
                                                  ),
                                                if (controller.snapX.value !=
                                                    null)
                                                  Positioned(
                                                    left:
                                                        size.width *
                                                        controller.snapX.value!,
                                                    top: 0,
                                                    bottom: 0,
                                                    child: Container(
                                                      width: 1,
                                                      color: Colors.pinkAccent,
                                                    ),
                                                  ),
                                                if (controller.snapY.value !=
                                                    null)
                                                  Positioned(
                                                    top:
                                                        size.height *
                                                        controller.snapY.value!,
                                                    left: 0,
                                                    right: 0,
                                                    child: Container(
                                                      height: 1,
                                                      color: Colors.pinkAccent,
                                                    ),
                                                  ),
                                                if (controller
                                                    .snap
                                                    .value
                                                    .isNotEmpty)
                                                  Positioned(
                                                    top: 0,
                                                    left: 4,
                                                    child: Text(
                                                      controller.snap.value,
                                                      style: const TextStyle(
                                                        color: Colors.pink,
                                                        fontSize: 10,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          );
                                        }),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          );
                        }),
                      ),
                      Obx(() {
                        controller.flow.revision.value;
                        final flow = controller.flow;
                        return SizedBox(
                          height: 42,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                onPressed:
                                    flow.page.value > 0
                                        ? () {
                                          flow.page.value--;
                                          controller.refreshSelected();
                                        }
                                        : null,
                                icon: const AppIcon('back', size: 18),
                              ),
                              Text(
                                'Certificate ${flow.page.value + 1} of ${flow.p.activeRows.length}',
                              ),
                              if (flow.recipient != null)
                                Flexible(
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 8),
                                    child: Text(
                                      flow
                                              .recipient!
                                              .cells
                                              .values
                                              .firstOrNull ??
                                          '',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppTheme.muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              IconButton(
                                onPressed:
                                    flow.page.value <
                                            flow.p.activeRows.length - 1
                                        ? () {
                                          flow.page.value++;
                                          controller.refreshSelected();
                                        }
                                        : null,
                                icon: const AppIcon('next', size: 18),
                              ),
                            ],
                          ),
                        );
                      }),
                      SizedBox(
                        height: 52,
                        child: Obx(
                          () => ListView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            children: [
                              const Center(
                                child: Text(
                                  'Insert field  ',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ),
                              for (final header in controller.flow.p.headers)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ActionChip(
                                    backgroundColor: AppTheme.highlight,
                                    label: Text(
                                      '{$header}',
                                      style: const TextStyle(
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                    onPressed:
                                        () => controller.addText('{$header}'),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ),
        bottom: Obx(() {
          final layer = controller.selectedLayer.value;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            transitionBuilder:
                (child, animation) => SlideTransition(
                  position: Tween(
                    begin: const Offset(0, .4),
                    end: Offset.zero,
                  ).animate(animation),
                  child: FadeTransition(opacity: animation, child: child),
                ),
            child:
                layer == null
                    ? DefaultToolBar(
                      key: const ValueKey('default'),
                      controller: controller,
                    )
                    : EditToolBar(
                      key: ValueKey('${layer.type}-${layer.id}'),
                      controller: controller,
                      layer: layer,
                    ),
          );
        }),
      ),
    ),
  );
}

class LayerSelection extends StatelessWidget {
  const LayerSelection({
    super.key,
    required this.layer,
    required this.selected,
    required this.size,
    required this.controller,
  });
  final LayerModel layer;
  final bool selected;
  final Size size;
  final EditorController controller;
  @override
  Widget build(BuildContext context) => Positioned(
    left: layer.x * size.width,
    top: layer.y * size.height,
    width: layer.w * size.width,
    height: layer.h * size.height,
    child: Transform.rotate(
      angle: layer.angle,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => controller.select(layer),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: SelectionBorder(selected)),
            ),
            if (layer.locked)
              const Positioned(
                right: 2,
                top: 2,
                child: AppIcon('lock', size: 14, color: AppTheme.teal),
              ),
            if (selected && !layer.locked) ...[
              for (final alignment in [
                Alignment.topLeft,
                Alignment.topCenter,
                Alignment.topRight,
                Alignment.centerLeft,
                Alignment.centerRight,
                Alignment.bottomLeft,
                Alignment.bottomCenter,
                Alignment.bottomRight,
              ])
                Align(
                  alignment: alignment,
                  child: GestureDetector(
                    onPanStart: (_) => controller.flow.snapshot(),
                    onPanUpdate:
                        (d) => controller.edit((l) {
                          final dx = d.delta.dx / size.width,
                              dy = d.delta.dy / size.height;
                          if (alignment.x < 0) {
                            final right = l.x + l.w;
                            l.x = (l.x + dx).clamp(0, right - .03);
                            l.w = right - l.x;
                          } else if (alignment.x > 0) {
                            l.w = (l.w + dx).clamp(.03, 1.5);
                          }
                          if (alignment.y < 0) {
                            final bottom = l.y + l.h;
                            l.y = (l.y + dy).clamp(0, bottom - .02);
                            l.h = bottom - l.y;
                          } else if (alignment.y > 0) {
                            l.h = (l.h + dy).clamp(.02, 1.5);
                          }
                        }, history: false),
                    child: Container(
                      width: 15,
                      height: 15,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: AppTheme.teal, width: 2),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: -34,
                left: layer.w * size.width / 2 - 12,
                child: GestureDetector(
                  onPanStart: (_) => controller.flow.snapshot(),
                  onPanUpdate:
                      (d) => controller.edit(
                        (l) => l.angle += d.delta.dx * .02,
                        history: false,
                      ),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.teal),
                    ),
                    child: const AppIcon(
                      'redo',
                      size: 14,
                      color: AppTheme.teal,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class SelectionBorder extends CustomPainter {
  SelectionBorder(this.selected);
  final bool selected;
  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color =
              selected ? AppTheme.teal : AppTheme.teal.withValues(alpha: .5)
          ..strokeWidth = selected ? 1.5 : 1
          ..style = PaintingStyle.stroke;
    if (selected) {
      canvas.drawRect(Offset.zero & size, paint);
      return;
    }
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(math.min(x + 4, size.width), 0),
        paint,
      );
      canvas.drawLine(
        Offset(x, size.height),
        Offset(math.min(x + 4, size.width), size.height),
        paint,
      );
    }
    for (var y = 0.0; y < size.height; y += 8) {
      canvas.drawLine(
        Offset(0, y),
        Offset(0, math.min(y + 4, size.height)),
        paint,
      );
      canvas.drawLine(
        Offset(size.width, y),
        Offset(size.width, math.min(y + 4, size.height)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(SelectionBorder oldDelegate) =>
      selected != oldDelegate.selected;
}

class CanvasPointerCenter extends StatelessWidget {
  const CanvasPointerCenter({
    super.key,
    required this.controller,
    required this.child,
  });
  final EditorController controller;
  final Widget child;
  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) => controller.activePointers.add(e.pointer),
    onPointerUp: (e) => controller.activePointers.remove(e.pointer),
    onPointerCancel: (e) => controller.activePointers.remove(e.pointer),
    child: Center(child: child),
  );
}

class CertificateViewport extends StatefulWidget {
  const CertificateViewport({
    super.key,
    required this.controller,
    required this.canvasSize,
    required this.viewportSize,
    required this.child,
  });
  final EditorController controller;
  final Size canvasSize, viewportSize;
  final Widget child;
  @override
  State<CertificateViewport> createState() => _CertificateViewportState();
}

class _CertificateViewportState extends State<CertificateViewport> {
  double startScale = 1, baseline = 1;
  Offset anchor = Offset.zero;
  bool dragLayer = false,
      wasMulti = false,
      blocked = false,
      historyStarted = false;
  int pointers = 0;
  Offset scenePoint(Offset point) => MatrixUtils.transformPoint(
    Matrix4.inverted(widget.controller.transform.value),
    point,
  );
  void resetAnchor(Offset focal, int count, double scale) {
    startScale = widget.controller.transform.value.getMaxScaleOnAxis();
    anchor = scenePoint(focal);
    pointers = count;
    baseline = scale;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onScaleStart: (details) {
      resetAnchor(details.localFocalPoint, details.pointerCount, 1);
      historyStarted = false;
      wasMulti = details.pointerCount > 1;
      dragLayer = false;
      blocked = false;
      final layer = widget.controller.selectedLayer.value;
      if (layer != null && details.pointerCount == 1) {
        final point =
            scenePoint(details.localFocalPoint) -
            Offset(
              (widget.viewportSize.width - widget.canvasSize.width) / 2,
              (widget.viewportSize.height - widget.canvasSize.height) / 2,
            );
        final rect = Rect.fromLTWH(
          layer.x * widget.canvasSize.width,
          layer.y * widget.canvasSize.height,
          layer.w * widget.canvasSize.width,
          layer.h * widget.canvasSize.height,
        );
        if (rect.contains(point)) {
          blocked = layer.locked;
          dragLayer = !blocked;
          if (blocked) {
            notice('Layer is locked');
          }
        }
      }
    },
    onScaleUpdate: (details) {
      if (details.pointerCount > 1) {
        wasMulti = true;
      }
      if (pointers != details.pointerCount) {
        resetAnchor(
          details.localFocalPoint,
          details.pointerCount,
          details.scale,
        );
      }
      if (dragLayer && !wasMulti && details.pointerCount == 1) {
        if (!historyStarted) {
          widget.controller.flow.snapshot();
          historyStarted = true;
        }
        widget.controller.move(
          details.focalPointDelta /
              widget.controller.transform.value.getMaxScaleOnAxis(),
          widget.canvasSize,
        );
        return;
      }
      if (!wasMulti &&
          (blocked || widget.controller.selectedLayer.value != null)) {
        return;
      }
      final scale = (startScale * details.scale / baseline).clamp(.25, 6.0);
      final translation = details.localFocalPoint - anchor * scale;
      widget.controller.transform.value =
          Matrix4.identity()
            ..scaleByDouble(scale, scale, scale, 1)
            ..setTranslationRaw(translation.dx, translation.dy, 0);
      widget.controller.zoom.value = scale;
    },
    onScaleEnd: (_) {
      widget.controller.snap.value = '';
      widget.controller.snapX.value = null;
      widget.controller.snapY.value = null;
    },
    child: ClipRect(
      child: AnimatedBuilder(
        animation: widget.controller.transform,
        builder:
            (context, child) => Transform(
              transform: widget.controller.transform.value,
              child: child,
            ),
        child: widget.child,
      ),
    ),
  );
}
