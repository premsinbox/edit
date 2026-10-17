import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../bloc/project/project_controller.dart';
import '../../../data/models/certificate_element.dart';
import '../../../render/certificate_painter.dart';

class CertificateCanvas extends StatefulWidget {
  const CertificateCanvas({super.key});

  @override
  State<CertificateCanvas> createState() => _CertificateCanvasState();
}

class _CertificateCanvasState extends State<CertificateCanvas> {
  DragMode _dragMode = DragMode.move;

  ProjectController get controller => Get.find<ProjectController>();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final project = controller.value;
      final pageSize = project.pageSize;
      final zoom = controller.zoom.value;
      return ColoredBox(
        color: Theme.of(context).canvasColor,
        child: InteractiveViewer(
          minScale: .3,
          maxScale: 3,
          constrained: false,
          boundaryMargin: const EdgeInsets.all(360),
          child: Padding(
            padding: const EdgeInsets.all(48),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) => _selectAt(details.localPosition / zoom),
              onDoubleTap: _editSelectedText,
              onPanStart: (details) {
                _dragMode = _modeFor(details.localPosition / zoom);
              },
              onPanUpdate: (details) {
                final delta = details.delta / zoom;
                switch (_dragMode) {
                  case DragMode.move:
                    controller.moveSelected(delta);
                  case DragMode.resize:
                    controller.resizeSelected(delta);
                  case DragMode.scaleText:
                    controller.resizeSelected(delta, scaleText: true);
                  case DragMode.rotate:
                    final element = controller.selectedElement;
                    if (element == null) {
                      return;
                    }
                    final center = _absoluteRect(element).center * zoom;
                    final local = details.localPosition;
                    controller.rotateSelected(
                      math.atan2(local.dy - center.dy, local.dx - center.dx) +
                          math.pi / 2,
                    );
                }
              },
              onPanEnd: (_) => controller.snapGuide.value = null,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .16),
                      blurRadius: 28,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: CustomPaint(
                  size: Size(pageSize.width * zoom, pageSize.height * zoom),
                  painter: CertificatePainter(
                    project: project,
                    pageIndex: controller.selectedPage.value,
                    images: controller.images,
                    selectedElementId: controller.selectedElementId.value,
                    showControls: true,
                    showGhost: true,
                    snapGuide: controller.snapGuide.value,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  void _selectAt(Offset pagePoint) {
    final elements = controller.elementsForSelectedPage().reversed;
    for (final element in elements) {
      if (_absoluteRect(element).inflate(12).contains(pagePoint)) {
        controller.selectElement(element.id);
        return;
      }
    }
    controller.selectElement(null);
  }

  DragMode _modeFor(Offset pagePoint) {
    final element = controller.selectedElement;
    if (element == null) {
      _selectAt(pagePoint);
      return DragMode.move;
    }
    final rect = _absoluteRect(element);
    if ((pagePoint - (rect.topCenter - const Offset(0, 36))).distance < 30) {
      return DragMode.rotate;
    }
    if ((pagePoint - rect.bottomRight).distance < 30 ||
        (pagePoint - rect.bottomLeft).distance < 30) {
      return DragMode.scaleText;
    }
    if ((pagePoint - rect.centerRight).distance < 30 ||
        (pagePoint - rect.bottomCenter).distance < 30) {
      return DragMode.resize;
    }
    _selectAt(pagePoint);
    return DragMode.move;
  }

  Rect _absoluteRect(CertificateElement element) {
    final size = controller.value.pageSize;
    return Rect.fromLTWH(
      element.rect.left * size.width,
      element.rect.top * size.height,
      element.rect.width * size.width,
      element.rect.height * size.height,
    );
  }

  void _editSelectedText() {
    final element = controller.selectedElement;
    if (element == null || element.type != CertificateElementType.text) {
      return;
    }
    final text = TextEditingController(text: element.template);
    Get.dialog<void>(
      AlertDialog(
        title: const Text('Edit text'),
        content: TextField(
          controller: text,
          autofocus: true,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'Enter template text'),
        ),
        actions: [
          TextButton(onPressed: Get.back, child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              controller.updateSelected(
                (item) => item.copyWith(template: text.text),
              );
              Get.back<void>();
            },
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

enum DragMode { move, resize, scaleText, rotate }
