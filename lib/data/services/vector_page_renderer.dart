import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/variables.dart';
import 'certificate_renderer.dart';
import 'code_service.dart';

/// Preserve certificate order: artwork/text segments stay in their original
/// positions, while each code stays vector geometry between those segments.
Future<String> vectorPage(
  Project p,
  Recipient row,
  int index,
  int width,
  int height,
  Map<String, ui.Image> images, {
  double? widthMm,
  double? heightMm,
}) async {
  final size = Size(width.toDouble(), height.toDouble());
  final target =
      applyBoxFit(BoxFit.contain, Size(p.ratio, 1), size).destination;
  final dx = (width - target.width) / 2, dy = (height - target.height) / 2;
  final svgWidth =
      widthMm == null ? '$width' : '${widthMm.toStringAsFixed(6)}mm';
  final svgHeight =
      heightMm == null ? '$height' : '${heightMm.toStringAsFixed(6)}mm';
  final out = StringBuffer(
    '<svg xmlns="http://www.w3.org/2000/svg" width="$svgWidth" height="$svgHeight" viewBox="0 0 $width $height"><rect width="$width" height="$height" fill="white"/><g transform="translate($dx $dy)">',
  );
  var first = true;
  final pending = <LayerModel>[];
  Future<void> flush() async {
    if (pending.isEmpty && (!first || p.images.isEmpty)) {
      first = false;
      return;
    }
    final recorder = ui.PictureRecorder();
    CertificatePainter(
      project: p,
      row: row,
      index: index,
      images: images,
      layers: List.of(pending),
      paintBackground: first,
    ).paint(Canvas(recorder), target);
    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(
        math.max(1, target.width.round()),
        math.max(1, target.height.round()),
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      out.write(
        '<image x="0" y="0" width="${target.width}" height="${target.height}" href="data:image/png;base64,${base64Encode(bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes))}"/>',
      );
    } finally {
      image?.dispose();
      picture.dispose();
    }
    pending.clear();
    first = false;
  }

  for (final layer in p.layersFor(row.id)) {
    if (!layer.isCode) {
      pending.add(layer);
      continue;
    }
    await flush();
    final w = layer.w * target.width,
        h = layer.h * target.height,
        cx = (layer.x + layer.w / 2) * target.width,
        cy = (layer.y + layer.h / 2) * target.height;
    String? logo;
    if (layer.code.kind == 'qr' && layer.code.logoPath.isNotEmpty) {
      final bytes = await File(layer.code.logoPath).readAsBytes();
      final type =
          layer.code.logoPath.toLowerCase().endsWith('.png')
              ? 'image/png'
              : 'image/jpeg';
      logo = 'data:$type;base64,${base64Encode(bytes)}';
    }
    final value = CodeService.resolve(layer, p, row, index);
    out.write(
      '<g opacity="${layer.opacity}" transform="translate($cx $cy) rotate(${layer.angle * 180 / math.pi}) scale(${layer.flipX ? -1 : 1} ${layer.flipY ? -1 : 1}) translate(${-w / 2} ${-h / 2})">',
    );
    out.write(
      CodeService.fragment(
        value,
        layer.code,
        w,
        h,
        layer.color,
        logoData: logo,
        label:
            layer.code.labelText.isEmpty
                ? null
                : Variables.resolve(
                  layer.code.labelText,
                  row.cells,
                  index,
                  p.name,
                ),
      ),
    );
    out.write('</g>');
  }
  await flush();
  out.write('</g></svg>');
  return out.toString();
}
