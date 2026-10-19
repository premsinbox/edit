import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../bloc/project/project_controller.dart';
import '../../../data/models/certificate_element.dart';
import '../../../render/certificate_painter.dart';

enum _Handle {
  move,
  left,
  right,
  top,
  bottom,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  rotate,
}

class CertificateCanvas extends StatefulWidget {
  const CertificateCanvas({super.key});
  @override
  State<CertificateCanvas> createState() => _CertificateCanvasState();
}

class _CertificateCanvasState extends State<CertificateCanvas> {
  final _pointers = <int>{};
  bool _editing = false;
  _Handle _handle = _Handle.move;
  Offset _origin = Offset.zero;
  Offset _previous = Offset.zero;
  CertificateElement? _original;
  double _fit = 1;
  Offset _pageOrigin = Offset.zero;

  ProjectController get controller => Get.find<ProjectController>();

  @override
  void dispose() {
    if (_editing) controller.endCanvasGesture();
    super.dispose();
  }

  Offset _pagePoint(Offset screen) =>
      (controller.canvasTransform.toScene(screen) - _pageOrigin) / _fit;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final project = controller.value;
      final imageCache = Map.of(controller.images);
      final zoom = controller.zoom.value;
      final page = controller.selectedPage.value;
      final selected = controller.selectedElementId.value;
      final guide = controller.snapGuide.value;
      return LayoutBuilder(
        builder: (context, constraints) {
          controller.canvasViewport = constraints.biggest;
          final margin = constraints.maxHeight < 180 ? 24.0 : 64.0;
          _fit = math.min(
            (constraints.maxWidth - margin).clamp(1.0, double.infinity) /
                project.pageSize.width,
            (constraints.maxHeight - margin).clamp(1.0, double.infinity) /
                project.pageSize.height,
          );
          final display = Size(
            project.pageSize.width * _fit,
            project.pageSize.height * _fit,
          );
          _pageOrigin = Offset(
            (constraints.maxWidth - display.width) / 2,
            (constraints.maxHeight - display.height) / 2,
          );
          return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _down,
            onPointerMove: _move,
            onPointerUp: _up,
            onPointerCancel: _up,
            child: ColoredBox(
              color: Theme.of(context).canvasColor,
              child: InteractiveViewer(
                key: const ValueKey('canvas-viewport'),
                transformationController: controller.canvasTransform,
                minScale: .25,
                maxScale: 6,
                panEnabled: !_editing,
                scaleEnabled: !_editing || _pointers.length > 1,
                boundaryMargin: EdgeInsets.all(
                  math.max(constraints.maxWidth, constraints.maxHeight),
                ),
                child: SizedBox.expand(
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .16),
                            blurRadius: 20,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: RepaintBoundary(
                        child: CustomPaint(
                          key: const ValueKey('master-canvas'),
                          size: display,
                          painter: CertificatePainter(
                            project: project,
                            pageIndex: page,
                            images: imageCache,
                            selectedElementId: selected,
                            showControls: true,
                            snapGuide: guide,
                            controlScale: 1 / (_fit * zoom),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    });
  }

  Rect _rect(CertificateElement element) {
    final size = controller.value.pageSize;
    return Rect.fromLTWH(
      element.rect.left * size.width,
      element.rect.top * size.height,
      element.rect.width * size.width,
      element.rect.height * size.height,
    );
  }

  Offset _unrotate(Offset point, CertificateElement element) {
    final center = _rect(element).center;
    final delta = point - center;
    final angle = -element.rotation;
    return center +
        Offset(
          delta.dx * math.cos(angle) - delta.dy * math.sin(angle),
          delta.dx * math.sin(angle) + delta.dy * math.cos(angle),
        );
  }

  void _down(PointerDownEvent event) {
    _pointers.add(event.pointer);
    if (_pointers.length > 1) {
      if (_editing) controller.endCanvasGesture();
      setState(() => _editing = false);
      return;
    }
    final point = _pagePoint(event.localPosition);
    final tolerance = 24 / (_fit * controller.zoom.value);
    var element = controller.selectedElement;
    _handle = _Handle.move;
    var hitHandle = false;
    if (element != null && !element.locked) {
      final rect = _rect(element);
      final local = _unrotate(point, element);
      final handles = <_Handle, Offset>{
        _Handle.rotate:
            rect.topCenter - Offset(0, 36 / (_fit * controller.zoom.value)),
        _Handle.topLeft: rect.topLeft,
        _Handle.topRight: rect.topRight,
        _Handle.bottomLeft: rect.bottomLeft,
        _Handle.bottomRight: rect.bottomRight,
        _Handle.left: rect.centerLeft,
        _Handle.right: rect.centerRight,
        _Handle.top: rect.topCenter,
        _Handle.bottom: rect.bottomCenter,
      };
      final hits =
          handles.entries
              .where((entry) => (entry.value - local).distance <= tolerance)
              .toList()
            ..sort(
              (a, b) => (a.value - local).distance.compareTo(
                (b.value - local).distance,
              ),
            );
      if (hits.isNotEmpty) {
        _handle = hits.first.key;
        hitHandle = true;
      }
    }
    if (!hitHandle) {
      element = null;
      for (final candidate in controller.elementsForSelectedPage().reversed) {
        if (!candidate.hidden &&
            _rect(candidate)
                .inflate(8 / (_fit * controller.zoom.value))
                .contains(_unrotate(point, candidate))) {
          element = candidate;
          break;
        }
      }
      controller.selectElement(element?.id);
    }
    if (element == null || element.locked) return;
    _origin = point;
    _previous = point;
    _original = element;
    controller.beginCanvasGesture();
    setState(() => _editing = true);
  }

  void _move(PointerMoveEvent event) {
    if (!_editing || _pointers.length != 1 || _original == null) return;
    final point = _pagePoint(event.localPosition);
    final original = _original!;
    if (_handle == _Handle.move) {
      controller.moveSelected(point - _previous);
    } else if (_handle == _Handle.rotate) {
      final center = _rect(original).center;
      controller.rotateSelected(
        math.atan2(point.dy - center.dy, point.dx - center.dx) + math.pi / 2,
      );
    } else {
      final delta = _unrotate(point, original) - _unrotate(_origin, original);
      final size = controller.value.pageSize;
      var left = original.rect.left, right = original.rect.right;
      var top = original.rect.top, bottom = original.rect.bottom;
      if ({
        _Handle.left,
        _Handle.topLeft,
        _Handle.bottomLeft,
      }.contains(_handle)) {
        left = (left + delta.dx / size.width).clamp(0, right - .04);
      }
      if ({
        _Handle.right,
        _Handle.topRight,
        _Handle.bottomRight,
      }.contains(_handle)) {
        right = (right + delta.dx / size.width).clamp(left + .04, 1);
      }
      if ({_Handle.top, _Handle.topLeft, _Handle.topRight}.contains(_handle)) {
        top = (top + delta.dy / size.height).clamp(0, bottom - .03);
      }
      if ({
        _Handle.bottom,
        _Handle.bottomLeft,
        _Handle.bottomRight,
      }.contains(_handle)) {
        bottom = (bottom + delta.dy / size.height).clamp(top + .03, 1);
      }
      controller.setSelectedRect(Rect.fromLTRB(left, top, right, bottom));
    }
    _previous = point;
  }

  void _up(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_editing) controller.endCanvasGesture();
    if (mounted) setState(() => _editing = false);
  }
}
