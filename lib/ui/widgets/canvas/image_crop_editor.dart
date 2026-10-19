import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

import '../../../data/models/background_image_model.dart';
import '../../../data/models/crop_data.dart';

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

class ImageCropEditor extends StatefulWidget {
  const ImageCropEditor({
    super.key,
    required this.background,
    required this.image,
    required this.onChanged,
    this.aspectRatio,
    this.height = 250,
    this.onGestureStart,
    this.onGestureEnd,
  });

  final BackgroundImageModel background;
  final ui.Image? image;
  final ValueChanged<CropData> onChanged;
  final double? aspectRatio;
  final double height;
  final VoidCallback? onGestureStart;
  final VoidCallback? onGestureEnd;

  @override
  State<ImageCropEditor> createState() => ImageCropEditorState();
}

class ImageCropEditorState extends State<ImageCropEditor> {
  _CropHandleType _activeHandle = _CropHandleType.none;
  Rect? _imageRect;

  @override
  Widget build(BuildContext context) {
    final image = widget.image;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      child: Container(
        height: widget.height,
        color: const Color(0xFF1E1E1E),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (image == null) {
              return const Center(
                child: Text(
                  'Add an image to crop',
                  style: TextStyle(color: Colors.white),
                ),
              );
            }

            final containerW = constraints.maxWidth;
            final containerH = constraints.maxHeight;
            final imgAspect = image.width / image.height;
            final availableW = math.max(1.0, containerW - 48);
            final availableH = math.max(1.0, containerH - 48);
            final boxAspect = availableW / availableH;

            double rw, rh;
            if (imgAspect > boxAspect) {
              rw = availableW;
              rh = availableW / imgAspect;
            } else {
              rh = availableH;
              rw = availableH * imgAspect;
            }
            final rleft = (containerW - rw) / 2;
            final rtop = (containerH - rh) / 2;
            _imageRect = Rect.fromLTWH(rleft, rtop, rw, rh);

            return GestureDetector(
              dragStartBehavior: DragStartBehavior.down,
              behavior: HitTestBehavior.opaque,
              onPanStart: (details) {
                _onPanStart(details.localPosition);
                if (_activeHandle != _CropHandleType.none) {
                  widget.onGestureStart?.call();
                }
              },
              onPanUpdate: (details) => _onPanUpdate(details.delta, image),
              onPanEnd: (_) => _endGesture(),
              onPanCancel: _endGesture,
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
  }

  void _endGesture() {
    if (_activeHandle != _CropHandleType.none) widget.onGestureEnd?.call();
    _activeHandle = _CropHandleType.none;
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
    } else if ((localPos.dy - cropScreen.top).abs() <= 24 &&
        localPos.dx >= cropScreen.left &&
        localPos.dx <= cropScreen.right) {
      _activeHandle = _CropHandleType.top;
    } else if ((localPos.dy - cropScreen.bottom).abs() <= 24 &&
        localPos.dx >= cropScreen.left &&
        localPos.dx <= cropScreen.right) {
      _activeHandle = _CropHandleType.bottom;
    } else if ((localPos.dx - cropScreen.left).abs() <= 24 &&
        localPos.dy >= cropScreen.top &&
        localPos.dy <= cropScreen.bottom) {
      _activeHandle = _CropHandleType.left;
    } else if ((localPos.dx - cropScreen.right).abs() <= 24 &&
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
    final ratio = widget.aspectRatio;

    if (_activeHandle == _CropHandleType.inside) {
      final w = currentCrop.right - currentCrop.left;
      final h = currentCrop.bottom - currentCrop.top;
      final newL = (currentCrop.left + ndx).clamp(0.0, 1.0 - w);
      final newT = (currentCrop.top + ndy).clamp(0.0, 1.0 - h);
      widget.onChanged(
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
          final desiredH = math.min((r - l) / normRatio, 1.0);
          r = l + desiredH * normRatio;
          final center = (t + b) / 2;
          t = (center - desiredH / 2).clamp(0.0, 1.0 - desiredH);
          b = t + desiredH;
        case _CropHandleType.left:
          l = (l + ndx).clamp(0.0, r - 0.05);
          final desiredH = math.min((r - l) / normRatio, 1.0);
          l = r - desiredH * normRatio;
          final center = (t + b) / 2;
          t = (center - desiredH / 2).clamp(0.0, 1.0 - desiredH);
          b = t + desiredH;
        case _CropHandleType.bottom:
          b = (b + ndy).clamp(t + 0.05, 1.0);
          final desiredW = math.min((b - t) * normRatio, 1.0);
          b = t + desiredW / normRatio;
          final center = (l + r) / 2;
          l = (center - desiredW / 2).clamp(0.0, 1.0 - desiredW);
          r = l + desiredW;
        case _CropHandleType.top:
          t = (t + ndy).clamp(0.0, b - 0.05);
          final desiredW = math.min((b - t) * normRatio, 1.0);
          t = b - desiredW / normRatio;
          final center = (l + r) / 2;
          l = (center - desiredW / 2).clamp(0.0, 1.0 - desiredW);
          r = l + desiredW;
        case _CropHandleType.none:
        case _CropHandleType.inside:
          break;
      }
    }

    widget.onChanged(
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
      canvas.drawCircle(point, 10, handlePaint);
      canvas.drawCircle(point, 10, handleBorder);
    }

    void drawEdge(Offset center, bool horizontal) {
      final rect =
          horizontal
              ? Rect.fromCenter(center: center, width: 40, height: 10)
              : Rect.fromCenter(center: center, width: 10, height: 40);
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
        .2126,
        .7152,
        .0722,
        0,
        0,
        .2126,
        .7152,
        .0722,
        0,
        0,
        .2126,
        .7152,
        .0722,
        0,
        0,
        0,
        0,
        0,
        1,
        0,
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
        1.2,
        0,
        0,
        0,
        -20,
        0,
        1.2,
        0,
        0,
        -20,
        0,
        0,
        1.2,
        0,
        -20,
        0,
        0,
        0,
        1,
        0,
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
