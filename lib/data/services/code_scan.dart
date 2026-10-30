import 'dart:io';
import 'dart:math' as math;
import 'package:image/image.dart' as img;
import 'package:zxing_lib/zxing.dart' as zx;
import 'package:zxing_lib/common.dart' as zc;
import '../../domain/entities/project.dart';
import 'code_service.dart';

/// Decode the rendered sample at its actual export pixel dimensions. This is a
/// digital check, not a guarantee for a particular printer, paper or scanner.
Future<Map<String, dynamic>> scanCode(Map<String, dynamic> args) async {
  final layer = LayerModel.fromJson(Map<String, dynamic>.from(args['layer']));
  final width = (args['width'] as num).round(),
      height = (args['height'] as num).round();
  if (width < 8 || height < 8 || width * height > 65000000) {
    return {'ok': false, 'message': 'Increase the code size or DPI.'};
  }
  final value = CodeService.normalize(args['value'], layer.code);
  final drawing = CodeService.drawing(
    value,
    layer.code,
    width.toDouble(),
    height.toDouble(),
  );
  if (drawing.modulePixels < 2) {
    return {
      'ok': false,
      'message':
          'Modules are smaller than 2 px. Enlarge the code or increase DPI.',
    };
  }
  img.Color color(int v) =>
      img.ColorRgb8((v >> 16) & 255, (v >> 8) & 255, v & 255);
  final image = img.Image(width: width, height: height);
  img.fill(image, color: color(layer.code.background));
  for (final bar in drawing.bars) {
    img.fillRect(
      image,
      x1: bar.left.round(),
      y1: bar.top.round(),
      x2: (bar.left + bar.width).round() - 1,
      y2: (bar.top + bar.height).round() - 1,
      color: color(layer.color),
    );
  }
  if (layer.code.logoPath.isNotEmpty && layer.code.kind == 'qr') {
    final logo = img.decodeImage(await File(layer.code.logoPath).readAsBytes());
    if (logo == null) {
      return {'ok': false, 'message': 'The QR logo cannot be read.'};
    }
    final side = (math.min(width, height) * .16).round(),
        x = (width - side) ~/ 2,
        y =
            ((height - (layer.code.label ? drawing.fontSize * 1.6 : 0) - side) /
                    2)
                .round();
    img.fillRect(
      image,
      x1: x - 2,
      y1: y - 2,
      x2: x + side + 2,
      y2: y + side + 2,
      color: color(layer.code.background),
    );
    final fitted = img.copyResize(
      logo,
      width: side,
      height: side,
      maintainAspect: true,
    );
    img.compositeImage(image, fitted, dstX: x, dstY: y);
  }
  final pixels = <int>[
    for (final p in image)
      0xff000000 | (p.r.toInt() << 16) | (p.g.toInt() << 8) | p.b.toInt(),
  ];
  final format = switch (layer.code.kind) {
    'qr' => zx.BarcodeFormat.qrCode,
    'code128' => zx.BarcodeFormat.code128,
    'code39' => zx.BarcodeFormat.code39,
    'ean13' => zx.BarcodeFormat.ean13,
    'upca' => zx.BarcodeFormat.upcA,
    _ => zx.BarcodeFormat.dataMatrix,
  };
  try {
    final result = zx.MultiFormatReader().decode(
      zx.BinaryBitmap(
        zc.HybridBinarizer(zx.RGBLuminanceSource(width, height, pixels)),
      ),
      zx.DecodeHint(possibleFormats: [format], tryHarder: true),
    );
    final match = result.text == value;
    return {
      'ok': match,
      'decoded': result.text,
      'message':
          match
              ? 'Decoded successfully at $width × $height px. Test a printed sample before a production run.'
              : 'Decoded data differs from the requested value.',
    };
  } catch (_) {
    return {
      'ok': false,
      'message':
          'This sample could not be decoded. Increase size, use darker bars and a light background, or remove the logo.',
    };
  }
}
