import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:path/path.dart' as path;
import '../../domain/entities/project.dart';
import '../../core/utils/variables.dart';
import '../../core/utils/text_layout.dart';
import 'watermark_renderer.dart';
import 'shape_renderer.dart';
import 'code_service.dart';
import 'code_painter.dart';

class ImageCacheService {
  static final Map<String, ui.Image> _images = {};
  static final Map<String, Future<ui.Image>> _pending = {};
  static Future<ui.Image> decode(String path, int size) async {
    final bytes = await File(path).readAsBytes();
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        final scale = math.min(
          1.0,
          size / math.max(descriptor.width, descriptor.height),
        );
        final codec = await descriptor.instantiateCodec(
          targetWidth: math.max(1, (descriptor.width * scale).round()),
          targetHeight: math.max(1, (descriptor.height * scale).round()),
        );
        try {
          return (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  static Set<String> pathsFor(
    Project project, {
    Recipient? row,
    int index = 0,
    bool master = false,
  }) {
    final background = backgroundFor(project, row, index);
    final paths = <String>{if (background != null) background.path};
    for (final layer in project.layersFor(master ? null : row?.id)) {
      if (layer.isCode &&
          layer.code.kind == 'qr' &&
          layer.code.logoPath.isNotEmpty) {
        paths.add(layer.code.logoPath);
      }
      if (layer.isArtwork) {
        final path =
            layer.column.isEmpty ? layer.path : row?.cells[layer.column] ?? '';
        if (path.isNotEmpty) {
          paths.add(path);
        }
      }
    }
    return paths;
  }

  static Future<Map<String, ui.Image>> load(
    Project project, {
    int size = 1600,
    Recipient? row,
    int index = 0,
    bool cache = true,
    bool master = false,
    Map<String, ui.Image> reuse = const {},
  }) async {
    final paths = pathsFor(project, row: row, index: index, master: master);
    final result = <String, ui.Image>{};
    for (final path in paths) {
      final key = '$path@$size';
      try {
        if (!cache) {
          result[path] = reuse[path] ?? await decode(path, size);
          continue;
        }
        if (!_images.containsKey(key)) {
          final pending = _pending.putIfAbsent(key, () => decode(path, size));
          try {
            _images[key] = await pending;
          } finally {
            _pending.remove(key);
          }
        }
        result[path] = _images[key]!;
      } catch (_) {
        continue;
      }
    }
    int retainedBytes() => _images.values.fold(
      0,
      (sum, image) => sum + image.width * image.height * 4,
    );
    while (_images.length > 1 &&
        (_images.length > 16 || retainedBytes() > 64 * 1024 * 1024)) {
      _images.remove(_images.keys.first);
    }
    return result;
  }
}

BackgroundAsset? backgroundFor(Project p, Recipient? row, int index) {
  if (p.images.isEmpty) {
    return null;
  }
  return switch (p.pairing) {
    'order' => index < p.images.length ? p.images[index] : null,
    'repeat' => p.images[index % p.images.length],
    'match' =>
      (row?.cells[p.matchColumn]?.trim().isNotEmpty ?? false)
          ? p.images
              .where(
                (i) =>
                    (i.name.isNotEmpty ? i.name : path.basename(i.path)) ==
                    row!.cells[p.matchColumn]!.trim(),
              )
              .firstOrNull
          : null,
    _ => p.images.first,
  };
}

class CertificatePainter extends CustomPainter {
  CertificatePainter({
    required this.project,
    required this.row,
    required this.index,
    required this.images,
    this.master = false,
    this.paintBackground = true,
    this.layers,
    this.fingerprint,
  });
  final List<LayerModel>? layers;
  final String? fingerprint;
  final bool master;
  final bool paintBackground;
  final Project project;
  final Recipient? row;
  final int index;
  final Map<String, ui.Image> images;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (paintBackground) canvas.drawColor(Colors.white, BlendMode.srcOver);
    final bg = backgroundFor(project, row, index);
    final image = images[bg?.path];
    if (paintBackground && bg != null && image != null) {
      final r = bg.crop;
      final src = Rect.fromLTWH(
        r[0] * image.width,
        r[1] * image.height,
        r[2] * image.width,
        r[3] * image.height,
      );
      final fitted = applyBoxFit(BoxFit.contain, src.size, size);
      final dest = Alignment.center.inscribe(
        fitted.destination,
        Offset.zero & size,
      );
      canvas.drawImageRect(
        image,
        src,
        dest,
        Paint()
          ..isAntiAlias = true
          ..filterQuality = FilterQuality.high,
      );
    }
    for (final l in (layers ?? project.layersFor(master ? null : row?.id))) {
      paintLayer(canvas, size, l);
    }
    canvas.restore();
  }

  void paintLayer(Canvas canvas, Size size, LayerModel l) {
    l = CanvasTextLayout.fit(l, project, row, index);
    final box = Rect.fromLTWH(
      l.x * size.width,
      l.y * size.height,
      l.w * size.width,
      l.h * size.height,
    );
    canvas.save();
    canvas.translate(box.center.dx, box.center.dy);
    canvas.rotate(l.angle);
    canvas.scale(l.flipX ? -1 : 1, l.flipY ? -1 : 1);
    canvas.translate(-box.width / 2, -box.height / 2);
    final rect = Offset.zero & box.size;
    canvas.saveLayer(
      rect.inflate(50),
      Paint()..color = Colors.white.withValues(alpha: l.opacity.clamp(0, 1)),
    );
    final color = Color(l.color);
    if (l.type == 'text') {
      var text = Variables.resolve(
        l.text,
        row?.cells ?? {},
        index,
        project.name,
      );
      text = switch (l.textCase) {
        'upper' => text.toUpperCase(),
        'lower' => text.toLowerCase(),
        'title' => text
            .split(' ')
            .map(
              (w) =>
                  w.isEmpty
                      ? w
                      : w[0].toUpperCase() + w.substring(1).toLowerCase(),
            )
            .join(' '),
        _ => text,
      };
      var fontSize = l.size * size.width / 1200;
      TextPainter make(double font) => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: l.font,
            fontFamilyFallback: const [
              'Noto Sans Tamil',
              'Noto Sans Devanagari',
              'Noto Sans Telugu',
            ],
            fontSize: font,
            color: color,
            fontWeight: l.bold ? FontWeight.bold : FontWeight.normal,
            fontStyle: l.italic ? FontStyle.italic : FontStyle.normal,
            decoration: TextDecoration.combine([
              if (l.underline) TextDecoration.underline,
              if (l.strike) TextDecoration.lineThrough,
            ]),
            letterSpacing: l.spacing * size.width / 1200,
            wordSpacing: l.wordSpacing * size.width / 1200,
            height: l.lineHeight,
            shadows:
                l.shadow
                    ? [
                      Shadow(
                        color: Colors.black38,
                        offset: Offset(font * .05, font * .05),
                        blurRadius: font * .1,
                      ),
                    ]
                    : null,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: switch (l.align) {
          'left' => TextAlign.left,
          'right' => TextAlign.right,
          'justify' => TextAlign.justify,
          _ => TextAlign.center,
        },
      )..layout(
        minWidth: math.max(1, box.width),
        maxWidth: math.max(1, box.width),
      );
      var painter = make(fontSize);
      final minimum = l.minSize * size.width / 1200;
      while (l.autoFit && painter.height > box.height && fontSize > minimum) {
        painter.dispose();
        fontSize = math.max(minimum, fontSize * .94);
        painter = make(fontSize);
      }
      canvas.save();
      canvas.clipRect(rect, doAntiAlias: true);
      painter.paint(
        canvas,
        Offset(0, math.max(0, (box.height - painter.height) / 2)),
      );
      canvas.restore();
      painter.dispose();
    } else if (l.type == 'watermark') {
      paintWatermark(canvas, rect, l, size.width / 1200);
    } else if (l.isCode && (l.type == 'barcode' || l.code.enabled)) {
      paintCode(
        canvas,
        box.size,
        l,
        CodeService.resolve(l, project, row, index),
        logo: images[l.code.logoPath],
        label:
            l.code.labelText.isEmpty
                ? null
                : Variables.resolve(
                  l.code.labelText,
                  row?.cells ?? {},
                  index,
                  project.name,
                ),
      );
    } else if (l.type == 'qr') {
      final text = Variables.resolve(
        l.text,
        row?.cells ?? {},
        index,
        project.name,
      );
      canvas.drawRect(rect, Paint()..color = Colors.white);
      final valid =
          QrValidator.validate(
            data: text.isEmpty ? ' ' : text,
            version: QrVersions.auto,
          ).status ==
          QrValidationStatus.valid;
      if (!valid) {
        canvas.drawRect(rect, Paint()..color = Colors.red.shade100);
        canvas.restore();
        canvas.restore();
        return;
      }
      final qr = QrPainter(
        data: text.isEmpty ? ' ' : text,
        version: QrVersions.auto,
        eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: color),
        dataModuleStyle: QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: color,
        ),
      );
      qr.paint(canvas, Size.square(math.min(box.width, box.height)));
    } else if (l.type == 'shape') {
      paintShape(
        canvas,
        rect,
        l.text,
        color,
        math.max(1, l.size * size.width / 1200),
      );
    } else {
      final path =
          l.column.isNotEmpty ? row?.cells[l.column] ?? l.path : l.path;
      final img = images[path];
      if (img != null) {
        final source = Rect.fromLTWH(
          l.crop[0] * img.width,
          l.crop[1] * img.height,
          l.crop[2] * img.width,
          l.crop[3] * img.height,
        );
        final fit = applyBoxFit(
          switch (l.fit) {
            'cover' => BoxFit.cover,
            'stretch' => BoxFit.fill,
            _ => BoxFit.contain,
          },
          source.size,
          box.size,
        );
        canvas.save();
        canvas.clipRect(rect, doAntiAlias: true);
        canvas.drawImageRect(
          img,
          Alignment.center.inscribe(fit.source, source),
          Alignment.center.inscribe(fit.destination, rect),
          Paint()
            ..isAntiAlias = true
            ..filterQuality = FilterQuality.high
            ..colorFilter =
                l.type == 'signature'
                    ? ColorFilter.mode(color, BlendMode.srcIn)
                    : null,
        );
        canvas.restore();
      }
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(CertificatePainter oldDelegate) =>
      fingerprint == null || oldDelegate.fingerprint != fingerprint;
}

class CertificateThumbnail extends StatefulWidget {
  const CertificateThumbnail({
    super.key,
    required this.project,
    this.row,
    this.index = 0,
  });
  final Project project;
  final Recipient? row;
  final int index;
  @override
  State<CertificateThumbnail> createState() => _ThumbnailState();
}

class _ThumbnailState extends State<CertificateThumbnail> {
  late Future<Map<String, ui.Image>> future;
  DateTime? lastEdited;
  @override
  void initState() {
    super.initState();
    lastEdited = widget.project.edited;
    future = ImageCacheService.load(
      widget.project,
      size: 1200,
      row: widget.row,
      index: widget.index,
    );
  }

  @override
  void didUpdateWidget(CertificateThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (lastEdited != widget.project.edited ||
        oldWidget.row?.id != widget.row?.id ||
        oldWidget.index != widget.index) {
      lastEdited = widget.project.edited;
      future = ImageCacheService.load(
        widget.project,
        size: 1200,
        row: widget.row,
        index: widget.index,
      );
    }
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AspectRatio(
      aspectRatio: widget.project.ratio,
      child: FutureBuilder<Map<String, ui.Image>>(
        future: future,
        builder:
            (_, snap) => CustomPaint(
              painter: CertificatePainter(
                project: widget.project,
                row: widget.row,
                index: widget.index,
                images: snap.data ?? {},
                fingerprint:
                    '${widget.project.id}:${widget.project.edited.microsecondsSinceEpoch}:${widget.row?.id}:${widget.index}:${identityHashCode(snap.data)}',
              ),
            ),
      ),
    ),
  );
}
