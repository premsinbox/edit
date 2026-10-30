import 'dart:math' as math;
import 'dart:ui';
import 'project.dart';

/// The same ordered handles are used by every editable element and crop frame.
enum ElementHandle {
  topLeft(-1, -1),
  top(0, -1),
  topRight(1, -1),
  left(-1, 0),
  right(1, 0),
  bottomLeft(-1, 1),
  bottom(0, 1),
  bottomRight(1, 1);

  const ElementHandle(this.dx, this.dy);
  final int dx, dy;
  bool get corner => dx != 0 && dy != 0;
}

class ElementGeometry {
  static Offset rotate(Offset point, double angle) => Offset(
    point.dx * math.cos(angle) - point.dy * math.sin(angle),
    point.dx * math.sin(angle) + point.dy * math.cos(angle),
  );
  static Rect rect(LayerModel layer, Size canvas) => Rect.fromLTWH(
    layer.x * canvas.width,
    layer.y * canvas.height,
    layer.w * canvas.width,
    layer.h * canvas.height,
  );
  static Offset handle(LayerModel layer, Size canvas, ElementHandle handle) {
    final box = rect(layer, canvas);
    return box.center +
        rotate(
          Offset(handle.dx * box.width / 2, handle.dy * box.height / 2),
          layer.angle,
        );
  }

  static bool contains(LayerModel layer, Size canvas, Offset point) {
    final box = rect(layer, canvas);
    final local = rotate(point - box.center, -layer.angle);
    return (Offset(-box.width / 2, -box.height / 2) & box.size).contains(local);
  }

  /// Delta is measured in canvas coordinates, once, from the gesture's start.
  /// Reconstructing from the start prevents cumulative rounding and anchor drift.
  static LayerModel resize(
    LayerModel start,
    ElementHandle handle,
    Offset delta,
    Size canvas,
  ) {
    if (start.locked) {
      return start.copy();
    }
    final box = rect(start, canvas);
    final local = rotate(delta, -start.angle);
    final minimum = math.max(4.0, canvas.shortestSide * .02);
    final maximum = canvas.longestSide * 4;
    var width = (box.width + handle.dx * local.dx).clamp(minimum, maximum);
    var height = (box.height + handle.dy * local.dy).clamp(minimum, maximum);
    if (handle.dx == 0) {
      width = box.width;
    }
    if (handle.dy == 0) {
      height = box.height;
    }
    if ((start.preserveAspect &&
            (handle.corner || start.isArtwork || start.type == 'text')) ||
        start.type == 'qr') {
      double factor;
      if (handle.dx == 0) {
        factor = height / box.height;
      } else if (handle.dy == 0) {
        factor = width / box.width;
      } else {
        factor =
            (box.width * width + box.height * height) /
            (box.width * box.width + box.height * box.height);
      }
      factor = factor.clamp(
        math.max(minimum / box.width, minimum / box.height),
        math.min(maximum / box.width, maximum / box.height),
      );
      width = box.width * factor;
      height = box.height * factor;
    }
    final center =
        box.center +
        rotate(
          Offset(
            handle.dx * (width - box.width) / 2,
            handle.dy * (height - box.height) / 2,
          ),
          start.angle,
        );
    final result =
        start.copy()
          ..x = (center.dx - width / 2) / canvas.width
          ..y = (center.dy - height / 2) / canvas.height
          ..w = width / canvas.width
          ..h = height / canvas.height;
    if (start.type == 'text' && start.scaleText) {
      result.size = (start.size *
              math.sqrt(width * height / (box.width * box.height)))
          .clamp(1, 1000);
    }
    return result;
  }

  static LayerModel rotation(
    LayerModel start,
    Offset pointerStart,
    Offset pointer,
    Size canvas, {
    bool snap = true,
  }) {
    if (start.locked) {
      return start.copy();
    }
    final center = rect(start, canvas).center;
    final initial = pointerStart - center, current = pointer - center;
    if (initial.distance < 1 || current.distance < 1) {
      return start.copy();
    }
    var angle =
        start.angle +
        math.atan2(current.dy, current.dx) -
        math.atan2(initial.dy, initial.dx);
    angle = math.atan2(math.sin(angle), math.cos(angle));
    final snapped = (angle / (math.pi / 4)).round() * (math.pi / 4);
    if (snap && (angle - snapped).abs() < math.pi / 60) {
      angle = snapped;
    }
    return start.copy()..angle = angle;
  }
}

/// Source coordinates, independent of the image frame and source file bytes.
class ImageCropGeometry {
  static List<double> cover(
    List<double> crop,
    double imageAspect,
    double frameAspect,
  ) {
    var width = crop[2], height = crop[3];
    final ratio = frameAspect / imageAspect;
    if (width / height > ratio) {
      width = height * ratio;
    } else {
      height = width / ratio;
    }
    return [
      crop[0] + (crop[2] - width) / 2,
      crop[1] + (crop[3] - height) / 2,
      width,
      height,
    ];
  }

  static List<double> constrain(List<double> rect) {
    final width = rect[2].clamp(.01, 1.0), height = rect[3].clamp(.01, 1.0);
    return [
      rect[0].clamp(0.0, 1 - width),
      rect[1].clamp(0.0, 1 - height),
      width,
      height,
    ];
  }

  static List<double> pan(List<double> start, Offset fraction) => constrain([
    start[0] - fraction.dx * start[2],
    start[1] - fraction.dy * start[3],
    start[2],
    start[3],
  ]);
  static List<double> zoom(
    List<double> start,
    double factor, {
    Offset focal = const Offset(.5, .5),
  }) {
    final scale = factor.clamp(.01, 100.0);
    final width = (start[2] / scale).clamp(.01, 1.0),
        height = (start[3] / scale).clamp(.01, 1.0);
    return constrain([
      start[0] + (start[2] - width) * focal.dx,
      start[1] + (start[3] - height) * focal.dy,
      width,
      height,
    ]);
  }

  static List<double> resize(
    List<double> start,
    ElementHandle handle,
    Offset fraction,
  ) {
    var left = start[0],
        top = start[1],
        right = left + start[2],
        bottom = top + start[3];
    if (handle.dx < 0) {
      left = (left + fraction.dx * start[2]).clamp(0, right - .01);
    }
    if (handle.dx > 0) {
      right = (right + fraction.dx * start[2]).clamp(left + .01, 1);
    }
    if (handle.dy < 0) {
      top = (top + fraction.dy * start[3]).clamp(0, bottom - .01);
    }
    if (handle.dy > 0) {
      bottom = (bottom + fraction.dy * start[3]).clamp(top + .01, 1);
    }
    return [left, top, right - left, bottom - top];
  }
}
