import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:qr_flutter/qr_flutter.dart';

import '../data/models/background_image_model.dart';
import '../data/models/certificate_element.dart';
import '../data/models/certificate_project.dart';
import '../data/models/certificate_row.dart';
import 'text_template_engine.dart';

class CertificatePainter extends CustomPainter {
  CertificatePainter({
    required this.project,
    required this.pageIndex,
    required Map<String, ui.Image> images,
    this.selectedElementId,
    this.showControls = false,
    this.showGhost = false,
    this.snapGuide,
    this.controlScale = 1,
  }) : images = Map.unmodifiable(images);

  final CertificateProject project;
  final int pageIndex;
  final Map<String, ui.Image> images;
  final String? selectedElementId;
  final bool showControls;
  final bool showGhost;
  final SnapGuide? snapGuide;
  final double controlScale;

  Size get pageSize => project.pageSize;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(
      size.width / pageSize.width,
      size.height / pageSize.height,
    );
    final offset = Offset(
      (size.width - pageSize.width * scale) / 2,
      (size.height - pageSize.height * scale) / 2,
    );
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.scale(scale);
    _paintPage(canvas);
    canvas.restore();
  }

  void paintRaw(Canvas canvas) {
    _paintPage(canvas);
  }

  void _paintPage(Canvas canvas) {
    final rows = project.activeRows;
    final row =
        pageIndex >= 0 && pageIndex < rows.length
            ? rows[pageIndex]
            : const CertificateRow(values: {});
    final background = backgroundForPage(row, pageIndex);
    _paintBackground(canvas, background);
    if (showGhost) {
      _paintGhost(canvas);
    }
    for (final element in elementsForPage(project, pageIndex)) {
      if (element.hidden) {
        continue;
      }
      _paintElement(canvas, element, row);
    }
    if (showControls && selectedElementId != null) {
      _paintGuides(canvas);
      for (final element in elementsForPage(project, pageIndex)) {
        if (!element.hidden && element.id == selectedElementId) {
          _paintSelection(canvas, element, true);
        }
      }
    }
  }

  void _paintBackground(Canvas canvas, BackgroundImageModel? background) {
    final rect = Offset.zero & pageSize;
    canvas.drawRect(rect, Paint()..color = const Color(0xFFFFFFFF));
    final image = background?.path == null ? null : images[background!.path!];
    if (image != null && background != null) {
      canvas.save();
      if (background.flipX || background.flipY) {
        canvas.translate(
          background.flipX ? pageSize.width : 0,
          background.flipY ? pageSize.height : 0,
        );
        canvas.scale(background.flipX ? -1 : 1, background.flipY ? -1 : 1);
      }
      final src = Rect.fromLTRB(
        image.width * background.crop.left,
        image.height * background.crop.top,
        image.width * background.crop.right,
        image.height * background.crop.bottom,
      );
      final paint = Paint();
      if (background.effect == ImageEffect.grayscale) {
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
      } else if (background.effect == ImageEffect.warm) {
        paint.colorFilter = const ColorFilter.mode(
          Color(0x22D97706),
          BlendMode.overlay,
        );
      } else if (background.effect == ImageEffect.cool) {
        paint.colorFilter = const ColorFilter.mode(
          Color(0x221D4ED8),
          BlendMode.overlay,
        );
      } else if (background.effect == ImageEffect.contrast) {
        paint.colorFilter = const ColorFilter.matrix(<double>[
          1.2,
          0,
          0,
          0,
          -12,
          0,
          1.2,
          0,
          0,
          -12,
          0,
          0,
          1.2,
          0,
          -12,
          0,
          0,
          0,
          1,
          0,
        ]);
      }
      canvas.drawImageRect(image, src, rect, paint);
      canvas.restore();
      return;
    }
    _paintGeneratedBackground(canvas, background);
  }

  void _paintGeneratedBackground(
    Canvas canvas,
    BackgroundImageModel? background,
  ) {
    final index = project.backgrounds.indexWhere(
      (item) => item.id == background?.id,
    );
    final palettes = [
      (const Color(0xFFFFFAF0), const Color(0xFFC9A24B)),
      (const Color(0xFFEEF5FF), const Color(0xFF3B6FB6)),
      (const Color(0xFFEFFAF3), const Color(0xFF2E8B57)),
    ];
    final pair = palettes[(index < 0 ? 0 : index) % palettes.length];
    final rect = Offset.zero & pageSize;
    canvas.drawRect(rect, Paint()..color = pair.$1);
    final border =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..color = pair.$2;
    canvas.drawRect(rect.deflate(28), border);
    canvas.drawRect(rect.deflate(52), border..strokeWidth = 2);
    final cornerPaint = Paint()..color = pair.$2;
    for (final point in [
      const Offset(54, 54),
      Offset(pageSize.width - 54, 54),
      Offset(54, pageSize.height - 54),
      Offset(pageSize.width - 54, pageSize.height - 54),
    ]) {
      canvas.drawCircle(point, 9, cornerPaint);
    }
  }

  void _paintGhost(Canvas canvas) {
    final paint =
        Paint()
          ..color = const Color(0x11000000)
          ..style = PaintingStyle.fill;
    canvas.drawRect(Offset.zero & pageSize, paint);
  }

  void _paintElement(
    Canvas canvas,
    CertificateElement element,
    CertificateRow row,
  ) {
    final rect = _absoluteRect(element.rect);
    canvas.save();
    canvas.translate(rect.center.dx, rect.center.dy);
    canvas.rotate(element.rotation);
    canvas.translate(-rect.center.dx, -rect.center.dy);
    switch (element.type) {
      case CertificateElementType.text:
        _paintText(canvas, element, rect, row);
      case CertificateElementType.qr:
        _paintQr(canvas, element, rect, row);
      case CertificateElementType.image:
      case CertificateElementType.signature:
        _paintAsset(canvas, element, rect, row);
    }
    canvas.restore();
  }

  void _paintText(
    Canvas canvas,
    CertificateElement element,
    Rect rect,
    CertificateRow row,
  ) {
    final result = TextTemplateEngine.resolve(
      template: element.template,
      row: row.values,
      index: pageIndex,
    );
    final text = _applyCase(result.text, element.caseMode);
    var size = element.fontSize;
    TextPainter painter;
    do {
      painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: element.fontFamily,
            fontFamilyFallback: const [
              'Noto Sans Tamil',
              'Noto Sans Devanagari',
              'Noto Sans Telugu',
              'Noto Sans Kannada',
              'Noto Sans Malayalam',
              'Noto Sans Bengali',
              'Noto Sans Gujarati',
              'Noto Sans Gurmukhi',
              'sans-serif',
            ],
            fontSize: size,
            fontWeight: element.bold ? FontWeight.w700 : FontWeight.w400,
            fontStyle: element.italic ? FontStyle.italic : FontStyle.normal,
            color: element.color.withValues(alpha: element.opacity),
            decoration: TextDecoration.combine([
              if (element.underline) TextDecoration.underline,
              if (element.strike) TextDecoration.lineThrough,
            ]),
            letterSpacing: element.letterSpacing,
            height: element.lineHeight,
            shadows: [
              if (element.shadowColor.a > 0)
                Shadow(
                  color: element.shadowColor,
                  blurRadius: element.shadowBlur,
                  offset: element.shadowOffset,
                ),
            ],
          ),
        ),
        textAlign: element.horizontalAlign,
        textDirection: TextDirection.ltr,
        maxLines: null,
      )..layout(maxWidth: rect.width);
      if (!element.autoFit ||
          painter.height <= rect.height ||
          size <= element.minFontSize) {
        break;
      }
      size -= 1;
    } while (true);
    if (element.highlightColor.a > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        Paint()..color = element.highlightColor.withValues(alpha: .7),
      );
    }
    final dy = switch (element.verticalAlign) {
      VerticalAlign.top => rect.top,
      VerticalAlign.middle => rect.center.dy - painter.height / 2,
      VerticalAlign.bottom => rect.bottom - painter.height,
    };
    painter.paint(canvas, Offset(rect.left, dy));
    if (element.outlineWidth > 0 && element.outlineColor.a > 0) {
      final outlinePainter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: element.fontFamily,
            fontSize: size,
            foreground:
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = element.outlineWidth
                  ..color = element.outlineColor,
          ),
        ),
        textAlign: element.horizontalAlign,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width);
      outlinePainter.paint(canvas, Offset(rect.left, dy));
    }
  }

  void _paintQr(
    Canvas canvas,
    CertificateElement element,
    Rect rect,
    CertificateRow row,
  ) {
    final result = TextTemplateEngine.resolve(
      template: element.template,
      row: row.values,
      index: pageIndex,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      Paint()..color = Colors.white,
    );
    canvas.save();
    canvas.translate(rect.left, rect.top);
    QrPainter(
      data: result.text,
      version: QrVersions.auto,
      gapless: true,
      eyeStyle: const QrEyeStyle(color: Colors.black),
      dataModuleStyle: const QrDataModuleStyle(color: Colors.black),
    ).paint(canvas, Size.square(rect.size.shortestSide));
    canvas.restore();
  }

  void _paintAsset(
    Canvas canvas,
    CertificateElement element,
    Rect rect, [
    CertificateRow? row,
  ]) {
    String? path = element.assetPath;
    if (row != null &&
        element.template.startsWith('{') &&
        element.template.endsWith('}')) {
      final key =
          element.template.substring(1, element.template.length - 1).trim();
      final val = (row.values[key] ?? '').trim();
      if (val.isNotEmpty) {
        if (images.containsKey(val)) {
          path = val;
        } else {
          for (final entry in images.entries) {
            if (p.basename(entry.key).toLowerCase() == val.toLowerCase() ||
                p.basenameWithoutExtension(entry.key).toLowerCase() ==
                    val.toLowerCase()) {
              path = entry.key;
              break;
            }
          }
        }
      }
    }
    final image = path == null ? null : images[path];
    if (image == null) {
      final paint =
          Paint()
            ..color =
                element.type == CertificateElementType.signature
                    ? const Color(0xFFF8FAFC)
                    : const Color(0xFFE5E7EB);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(8)),
        paint,
      );
      final icon =
          element.type == CertificateElementType.signature
              ? 'Signature'
              : 'Image';
      final painter = TextPainter(
        text: TextSpan(
          text: icon,
          style: const TextStyle(color: Color(0xFF525252), fontSize: 18),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width);
      painter.paint(
        canvas,
        rect.center - Offset(painter.width / 2, painter.height / 2),
      );
      return;
    }
    canvas.save();
    if (element.flipX || element.flipY) {
      canvas.translate(
        element.flipX ? rect.left + rect.width : rect.left,
        element.flipY ? rect.top + rect.height : rect.top,
      );
      canvas.scale(element.flipX ? -1 : 1, element.flipY ? -1 : 1);
      canvas.translate(-rect.left, -rect.top);
    }

    Rect destRect = rect;
    final sourceRect = Rect.fromLTRB(
      image.width * element.crop.left,
      image.height * element.crop.top,
      image.width * element.crop.right,
      image.height * element.crop.bottom,
    );
    final imgW = sourceRect.width;
    final imgH = sourceRect.height;
    if (imgW > 0 && imgH > 0) {
      if (element.boxFit == 'contain') {
        final scale = math.min(rect.width / imgW, rect.height / imgH);
        final fw = imgW * scale;
        final fh = imgH * scale;
        destRect = Rect.fromLTWH(
          rect.left + (rect.width - fw) / 2,
          rect.top + (rect.height - fh) / 2,
          fw,
          fh,
        );
      } else if (element.boxFit == 'cover') {
        final scale = math.max(rect.width / imgW, rect.height / imgH);
        final fw = imgW * scale;
        final fh = imgH * scale;
        destRect = Rect.fromLTWH(
          rect.left + (rect.width - fw) / 2,
          rect.top + (rect.height - fh) / 2,
          fw,
          fh,
        );
      }
    }

    if (element.boxFit == 'cover') {
      canvas.clipRect(rect);
    }

    final paint =
        Paint()
          ..filterQuality = FilterQuality.high
          ..color = Colors.white.withValues(alpha: element.opacity);

    canvas.drawImageRect(image, sourceRect, destRect, paint);
    canvas.restore();
  }

  void _paintSelection(
    Canvas canvas,
    CertificateElement element,
    bool selected,
  ) {
    if (!selected) {
      return;
    }
    final rect = _absoluteRect(element.rect);
    canvas.save();
    canvas.translate(rect.center.dx, rect.center.dy);
    canvas.rotate(element.rotation);
    canvas.translate(-rect.center.dx, -rect.center.dy);
    final paint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * controlScale
          ..color = const Color(0xFF7C3AED);
    canvas.drawRect(rect, paint);
    final fill = Paint()..color = Colors.white;
    final points = [
      rect.topLeft,
      rect.topCenter,
      rect.topRight,
      rect.centerLeft,
      rect.centerRight,
      rect.bottomLeft,
      rect.bottomCenter,
      rect.bottomRight,
    ];
    for (final point in points) {
      canvas.drawCircle(point, 7 * controlScale, fill);
      canvas.drawCircle(point, 7 * controlScale, paint);
    }
    final rotate = rect.topCenter - Offset(0, 36 * controlScale);
    canvas.drawLine(rect.topCenter, rotate, paint);
    canvas.drawCircle(rotate, 8 * controlScale, fill);
    canvas.drawCircle(rotate, 8 * controlScale, paint);
    canvas.restore();
  }

  void _paintGuides(Canvas canvas) {
    final guide = snapGuide;
    if (guide == null) {
      return;
    }
    final paint =
        Paint()
          ..color = const Color(0xFFE11D48)
          ..strokeWidth = 1.5;
    if (guide == SnapGuide.verticalCenter) {
      canvas.drawLine(
        Offset(pageSize.width / 2, 0),
        Offset(pageSize.width / 2, pageSize.height),
        paint,
      );
    } else {
      canvas.drawLine(
        Offset(0, pageSize.height / 2),
        Offset(pageSize.width, pageSize.height / 2),
        paint,
      );
    }
  }

  Rect _absoluteRect(Rect relative) => Rect.fromLTWH(
    relative.left * pageSize.width,
    relative.top * pageSize.height,
    relative.width * pageSize.width,
    relative.height * pageSize.height,
  );

  BackgroundImageModel? backgroundForPage(CertificateRow row, int index) {
    final override = project.pageBackgroundOverrides[index];
    if (override != null) return override;
    final selected =
        project.backgrounds.where((item) => item.selected).toList();
    if (selected.isEmpty) {
      return project.backgrounds.isEmpty ? null : project.backgrounds.first;
    }
    return switch (project.pairingMode) {
      BackgroundPairingMode.oneForAll => selected.first,
      BackgroundPairingMode.byColumn => () {
        final val = (row.values[project.pairingColumn] ?? '').trim();
        final parsed = int.tryParse(val);
        if (parsed != null) {
          final idx = (parsed - 1).clamp(0, selected.length - 1);
          return selected[idx];
        }
        for (final item in selected) {
          if (item.name.toLowerCase() == val.toLowerCase()) return item;
          if (item.path != null) {
            if (p.basename(item.path!).toLowerCase() == val.toLowerCase()) {
              return item;
            }
            if (p.basenameWithoutExtension(item.path!).toLowerCase() ==
                val.toLowerCase()) {
              return item;
            }
          }
        }
        return selected.first;
      }(),
      BackgroundPairingMode.orderRepeating => selected[index % selected.length],
    };
  }

  static List<CertificateElement> elementsForPage(
    CertificateProject project,
    int pageIndex,
  ) {
    final overrides = project.pageOverrides[pageIndex] ?? const {};
    final masterIds = project.masterElements.map((item) => item.id).toSet();
    return [
      ...project.masterElements.map(
        (element) => overrides[element.id] ?? element,
      ),
      ...overrides.values.where((element) => !masterIds.contains(element.id)),
    ];
  }

  String _applyCase(String value, TextCaseMode mode) {
    return switch (mode) {
      TextCaseMode.none => value,
      TextCaseMode.upper => value.toUpperCase(),
      TextCaseMode.lower => value.toLowerCase(),
      TextCaseMode.title => value
          .split(RegExp(r'\s+'))
          .map(
            (word) =>
                word.isEmpty
                    ? word
                    : '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
          )
          .join(' '),
    };
  }

  @override
  bool shouldRepaint(covariant CertificatePainter oldDelegate) {
    return oldDelegate.project != project ||
        oldDelegate.pageIndex != pageIndex ||
        oldDelegate.selectedElementId != selectedElementId ||
        oldDelegate.images != images ||
        oldDelegate.showControls != showControls ||
        oldDelegate.snapGuide != snapGuide ||
        oldDelegate.controlScale != controlScale;
  }
}

enum SnapGuide { verticalCenter, horizontalCenter }
