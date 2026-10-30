import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../domain/entities/project.dart';
import '../../domain/entities/element_geometry.dart';
import '../../data/services/certificate_renderer.dart';
import '../../core/theme/app_theme.dart';
import 'editor_controller.dart';
import 'selection_overlay.dart';
import 'inline_text_editor.dart';

class CanvasWorkspace extends StatefulWidget {
  const CanvasWorkspace({super.key, required this.controller});
  final EditorController controller;
  @override
  State<CanvasWorkspace> createState() => _CanvasWorkspaceState();
}

class _CanvasWorkspaceState extends State<CanvasWorkspace> {
  final viewportKey = GlobalKey();
  late double ratio;
  late Worker watcher;
  late Worker textWatcher;
  Matrix4? beforeText;
  Size? focusedViewport;
  EditorController get c => widget.controller;
  Size canvasSize = Size.zero, viewportSize = Size.zero;
  Offset get origin => Offset(
    (viewportSize.width - canvasSize.width) / 2,
    (viewportSize.height - canvasSize.height) / 2,
  );
  @override
  void initState() {
    super.initState();
    ratio = c.flow.p.ratio;
    watcher = ever(c.flow.revision, (_) {
      if (mounted && ratio != c.flow.p.ratio) {
        setState(() => ratio = c.flow.p.ratio);
      }
    });
    textWatcher = ever(c.editingText, (editing) {
      if (editing) {
        beforeText = c.transform.value.clone();
        focusedViewport = null;
      } else if (beforeText != null) {
        c.transform.value = beforeText!;
        c.zoom.value = beforeText!.getMaxScaleOnAxis();
        beforeText = null;
        focusedViewport = null;
      }
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    watcher.dispose();
    textWatcher.dispose();
    super.dispose();
  }

  Offset toCanvas(Offset global) {
    final box = viewportKey.currentContext!.findRenderObject() as RenderBox;
    return MatrixUtils.transformPoint(
          Matrix4.inverted(c.transform.value),
          box.globalToLocal(global),
        ) -
        origin;
  }

  Offset toScreen(Offset point) =>
      MatrixUtils.transformPoint(c.transform.value, point + origin);
  double initialScale = 1, baseline = 1;
  Offset anchor = Offset.zero;
  int pointers = 0;
  bool multi = false, moving = false;
  LayerModel? cropStart, moveStart;
  Offset movePoint = Offset.zero;
  Offset cropFocal = Offset.zero;
  void start(ScaleStartDetails details) {
    initialScale = c.transform.value.getMaxScaleOnAxis();
    baseline = 1;
    pointers = details.pointerCount;
    multi = pointers > 1 || c.activePointers.length > 1;
    moving = false;
    anchor = MatrixUtils.transformPoint(
      Matrix4.inverted(c.transform.value),
      details.localFocalPoint,
    );
    cropStart = c.cropDraft.value?.copy();
    cropFocal = toCanvas(details.focalPoint);
    if (cropStart != null) {
      return;
    }
    if (c.editingText.value && details.pointerCount == 1) {
      moving = false;
      return;
    }
    if (!multi) {
      final point = toCanvas(details.focalPoint);
      final hit =
          c.renderLayers.reversed
              .where((l) => ElementGeometry.contains(l, canvasSize, point))
              .firstOrNull;
      if (hit != null && hit.id != c.selectedLayer.value?.id) c.select(hit);
    }
    final selected = c.selectedLayer.value;
    moving =
        !multi &&
        selected != null &&
        ElementGeometry.contains(
          selected,
          canvasSize,
          toCanvas(details.focalPoint),
        ) &&
        c.beginTransform();
    moveStart = moving ? selected?.copy() : null;
    movePoint = toCanvas(details.focalPoint);
  }

  void update(ScaleUpdateDetails details) {
    if (cropStart != null) {
      final layer = cropStart!;
      final local = ElementGeometry.rotate(
        toCanvas(details.focalPoint) - cropFocal,
        -layer.angle,
      );
      final box = ElementGeometry.rect(layer, canvasSize);
      final zoomed = ImageCropGeometry.zoom(layer.crop, details.scale);
      c.previewCrop(
        ImageCropGeometry.pan(
          zoomed,
          Offset(local.dx / box.width, local.dy / box.height),
        ),
      );
      return;
    }
    if (details.pointerCount > 1) {
      multi = true;
      c.endTransform();
    }
    if (pointers != details.pointerCount) {
      initialScale = c.transform.value.getMaxScaleOnAxis();
      baseline = details.scale;
      anchor = MatrixUtils.transformPoint(
        Matrix4.inverted(c.transform.value),
        details.localFocalPoint,
      );
      pointers = details.pointerCount;
    }
    if (c.editingText.value && !multi) {
      return;
    }
    if (moving && !multi) {
      final current = toCanvas(details.focalPoint);
      c.move(current - movePoint, canvasSize, start: moveStart);
      return;
    }
    if (!multi && c.selectedLayer.value != null) {
      return;
    }
    final scale = (initialScale * details.scale / baseline).clamp(.25, 6.0);
    final translation = details.localFocalPoint - anchor * scale;
    c.transform.value =
        Matrix4.identity()
          ..scaleByDouble(scale, scale, scale, 1)
          ..setTranslationRaw(translation.dx, translation.dy, 0);
    c.zoom.value = scale;
  }

  Offset doubleTapPoint = Offset.zero;
  void tap(TapUpDetails details) {
    if (c.cropDraft.value != null) {
      return;
    }
    final point = toCanvas(details.globalPosition);
    LayerModel? hit;
    for (final l in c.renderLayers.reversed) {
      if (ElementGeometry.contains(l, canvasSize, point)) {
        hit = l;
        break;
      }
    }
    c.select(hit);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      viewportSize = constraints.biggest;
      final width = math
          .min(
            constraints.maxWidth - 48,
            math.max(40, constraints.maxHeight - 96) * ratio,
          )
          .clamp(24.0, double.infinity);
      canvasSize = Size(width, width / ratio);
      if (c.editingText.value && focusedViewport != viewportSize) {
        focusedViewport = viewportSize;
        final layer = c.selectedLayer.value;
        if (layer != null) {
          final readable = 22 / (layer.size * width / 1200);
          final fitWidth = viewportSize.width * .88 / (layer.w * width);
          final scale = math.min(readable, fitWidth).clamp(1.0, 6.0);
          final center =
              origin +
              Offset(
                (layer.x + layer.w / 2) * canvasSize.width,
                (layer.y + layer.h / 2) * canvasSize.height,
              );
          final translation = viewportSize.center(Offset.zero) - center * scale;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && c.editingText.value) {
              c.transform.value =
                  Matrix4.identity()
                    ..scaleByDouble(scale, scale, scale, 1)
                    ..setTranslationRaw(translation.dx, translation.dy, 0);
              c.zoom.value = scale;
            }
          });
        }
      }
      return Listener(
        onPointerDown: (e) => c.activePointers.add(e.pointer),
        onPointerUp: (e) => c.activePointers.remove(e.pointer),
        onPointerCancel: (e) => c.activePointers.remove(e.pointer),
        child: Container(
          key: viewportKey,
          color:
              Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xff0b141a)
                  : AppTheme.canvas,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: tap,
                  onDoubleTapDown: (d) => doubleTapPoint = d.globalPosition,
                  onDoubleTap: () {
                    final point = toCanvas(doubleTapPoint);
                    final text =
                        c.renderLayers.reversed
                            .where(
                              (l) =>
                                  l.type == 'text' &&
                                  ElementGeometry.contains(
                                    l,
                                    canvasSize,
                                    point,
                                  ),
                            )
                            .firstOrNull;
                    if (text != null) {
                      c.select(text);
                      c.beginTextEdit();
                      return;
                    }
                    if (c.cropDraft.value != null) {
                      c.resetCrop();
                    } else {
                      c.setZoom(1);
                    }
                  },
                  onScaleStart: start,
                  onScaleUpdate: update,
                  onScaleEnd: (_) {
                    c.endTransform();
                    cropStart = null;
                    c.snap.value = '';
                    c.snapX.value = null;
                    c.snapY.value = null;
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
                          width: canvasSize.width,
                          height: canvasSize.height,
                          child: _CanvasArtwork(
                            controller: c,
                            size: canvasSize,
                          ),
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
                      (context, _) => Obx(() {
                        c.flow.revision.value;
                        final layer = c.displayLayer;
                        if (layer == null) {
                          return const SizedBox.shrink();
                        }
                        return ElementSelectionOverlay(
                          key: ValueKey('selection-${layer.id}'),
                          controller: c,
                          layer: layer,
                          canvas: canvasSize,
                          viewport: viewportSize,
                          toScreen: toScreen,
                          toCanvas: toCanvas,
                          cropping: c.cropDraft.value != null,
                        );
                      }),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Static content above/below the selected layer has its own repaint boundary.
/// Only the selected artwork and lightweight overlay repaint during a drag.
class _CanvasArtwork extends StatelessWidget {
  const _CanvasArtwork({required this.controller, required this.size});
  final EditorController controller;
  final Size size;
  @override
  Widget build(BuildContext context) => Obx(() {
    final c = controller;
    c.flow.revision.value;
    c.images.length;
    final layers = c.renderLayers;
    final selected = c.selectedLayer.value;
    final index = layers.indexWhere((l) => l.id == selected?.id);
    final below = index < 0 ? layers : layers.take(index).toList();
    final above = index < 0 ? <LayerModel>[] : layers.skip(index + 1).toList();
    final current = index < 0 ? null : layers[index];
    final p = c.flow.p;
    final row = c.flow.recipient;
    final common = {
      'ratio': p.ratio,
      'row': row?.cells,
      'index': c.flow.page.value,
      'project': p.name,
      'images': {for (final e in c.images.entries) e.key: e.value.hashCode},
    };
    final base = CertificatePainter(
      project: p,
      row: row,
      index: c.flow.page.value,
      images: Map.of(c.images),
      layers: below,
      fingerprint: jsonEncode({
        ...common,
        'background': backgroundFor(p, row, c.flow.page.value)?.toJson(),
        'layers': below.map((l) => l.toJson()).toList(),
      }),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            key: const ValueKey('canvas-artwork'),
            painter: base,
          ),
        ),
        if (current != null && !(c.editingText.value && current.type == 'text'))
          RepaintBoundary(
            child: CustomPaint(
              painter: _LayerPainter(
                base,
                [current],
                jsonEncode({
                  ...common,
                  'layers': [current.toJson()],
                }),
              ),
            ),
          ),
        if (current != null && c.editingText.value && current.type == 'text')
          InlineTextEditor(controller: c, layer: current, canvas: size),
        if (above.isNotEmpty)
          RepaintBoundary(
            child: CustomPaint(
              painter: _LayerPainter(
                base,
                above,
                jsonEncode({
                  ...common,
                  'layers': above.map((l) => l.toJson()).toList(),
                }),
              ),
            ),
          ),
        IgnorePointer(
          child: Obx(
            () => CustomPaint(
              painter: _SnapPainter(c.snapX.value, c.snapY.value, c.snap.value),
            ),
          ),
        ),
      ],
    );
  });
}

class _LayerPainter extends CustomPainter {
  _LayerPainter(this.renderer, this.layers, this.fingerprint);
  final CertificatePainter renderer;
  final List<LayerModel> layers;
  final String fingerprint;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final layer in layers) {
      renderer.paintLayer(canvas, size, layer);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LayerPainter old) => old.fingerprint != fingerprint;
}

class _SnapPainter extends CustomPainter {
  _SnapPainter(this.x, this.y, this.label);
  final double? x, y;
  final String label;
  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = Colors.pinkAccent
          ..strokeWidth = 1;
    if (x != null) {
      canvas.drawLine(
        Offset(x! * size.width, 0),
        Offset(x! * size.width, size.height),
        paint,
      );
    }
    if (y != null) {
      canvas.drawLine(
        Offset(0, y! * size.height),
        Offset(size.width, y! * size.height),
        paint,
      );
    }
    if (label.isNotEmpty) {
      final text = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(color: Colors.pink, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, const Offset(4, 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_SnapPainter old) =>
      x != old.x || y != old.y || label != old.label;
}
