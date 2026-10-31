import 'dart:convert';
import 'dart:math' as math;
import 'package:barcode/barcode.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/variables.dart';

class CodeDrawing {
  CodeDrawing(
    this.bars,
    this.label,
    this.fontSize,
    this.labelY,
    this.modulePixels,
  );
  final List<BarcodeBar> bars;
  final String label;
  final double fontSize, labelY, modulePixels;
}

class CodeService {
  static Barcode encoder(CodeOptions options) => switch (options.kind) {
    'qr' => Barcode.qrCode(
      errorCorrectLevel: switch (options.logoPath.isNotEmpty
          ? 'H'
          : options.correction) {
        'L' => BarcodeQRCorrectionLevel.low,
        'M' => BarcodeQRCorrectionLevel.medium,
        'Q' => BarcodeQRCorrectionLevel.quartile,
        _ => BarcodeQRCorrectionLevel.high,
      },
    ),
    'code128' => Barcode.code128(),
    'code39' => Barcode.code39(),
    'ean13' => Barcode.ean13(),
    'upca' => Barcode.upcA(),
    'data-matrix' => Barcode.dataMatrix(),
    _ => throw const FormatException('Choose a supported code type.'),
  };
  static String checkDigit(String value) {
    var sum = 0, weight = 3;
    for (var i = value.length - 1; i >= 0; i--) {
      sum += int.parse(value[i]) * weight;
      weight = weight == 3 ? 1 : 3;
    }
    return ((10 - sum % 10) % 10).toString();
  }

  static String normalize(String value, CodeOptions options) {
    if (!options.margin.isFinite || options.margin < 0 || options.margin > 20) {
      throw const FormatException('Use a quiet zone from 0 to 20 modules.');
    }
    if (['code128', 'data-matrix'].contains(options.kind) &&
        value.runes.any((v) => v > 127)) {
      throw const FormatException(
        'Use ASCII content for this format, or choose QR for Unicode text.',
      );
    }
    if (value.isEmpty) throw const FormatException('Code content is empty.');
    if (options.kind == 'ean13' || options.kind == 'upca') {
      final length = options.kind == 'ean13' ? 13 : 12;
      if (!RegExp(r'^\d+$').hasMatch(value) ||
          ![length - 1, length].contains(value.length)) {
        throw FormatException(
          'Use ${length - 1} digits (automatic check digit), or $length digits including a valid check digit.',
        );
      }
      if (value.length == length - 1) {
        value += checkDigit(value);
      } else if (value[length - 1] !=
          checkDigit(value.substring(0, length - 1))) {
        throw const FormatException('The retail check digit is incorrect.');
      }
    }
    if (options.kind == 'code39' &&
        !RegExp(r'^[A-Z0-9 .$/+%\-]+$').hasMatch(value)) {
      throw const FormatException(
        'Code 39 allows uppercase A–Z, digits, space and - . \$ / + %.',
      );
    }
    encoder(options).verify(value);
    return value;
  }

  static String? error(String value, CodeOptions options) {
    try {
      normalize(value, options);
      return null;
    } catch (e) {
      return e.toString().replaceFirst(
        RegExp(r'^(FormatException|BarcodeException):\s*'),
        '',
      );
    }
  }

  static String resolve(
    LayerModel layer,
    Project p,
    Recipient? row,
    int index,
  ) => Variables.resolve(layer.text, row?.cells ?? {}, index, p.name);
  static Map<String, List<String>> validate(Project p) {
    final result = <String, List<String>>{}, seen = <String, String>{};
    final rows = p.activeRows;
    final rowNumbers = {
      for (var i = 0; i < p.rows.length; i++) p.rows[i].id: i + 1,
    };
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (p.isCodeGeneration && !p.layersFor(row.id).any((l) => l.isCode)) {
        result[row.id] = ['Add a code element in Design.'];
      }
      for (final layer in p.layersFor(row.id).where((l) => l.isCode)) {
        final options = layer.code;
        // Existing certificate QRs retain QrValidator / QrPainter behavior.
        if (layer.type == 'qr' && !options.enabled && !p.isCodeGeneration) {
          continue;
        }
        final missing = Variables.missing(
          '${layer.text} ${options.label ? options.labelText : ""}',
          p.headers,
        );
        String? problem =
            missing.isEmpty
                ? error(resolve(layer, p, row, i), options)
                : 'Missing column: ${missing.join(', ')}';
        if (problem == null && options.rejectDuplicates) {
          final value = normalize(resolve(layer, p, row, i), options),
              key = '${layer.id}:$value';
          if (seen.containsKey(key)) {
            problem = 'Duplicate code (also row ${seen[key]}).';
          } else {
            seen[key] = '${rowNumbers[row.id]}';
          }
        }
        if (problem != null) {
          (result[row.id] ??= []).add(
            '${CodeOptions.types[options.kind] ?? 'Code'}: $problem',
          );
        }
      }
    }
    return result;
  }

  static CodeDrawing drawing(
    String input,
    CodeOptions options,
    double width,
    double height, {
    String? label,
  }) {
    final value = normalize(input, options);
    final font =
        options.label
            ? math.max(5.0, math.min(height * .13, width * .055))
            : 0.0;
    final labelHeight = options.label ? font * 1.6 : 0.0;
    final availableH = math.max(1.0, height - labelHeight);
    final reference =
        encoder(options)
            .make(
              value,
              width: 1000,
              height: options.matrix ? 1000 : 100,
              drawText: false,
            )
            .whereType<BarcodeBar>()
            .where((b) => b.black)
            .toList();
    if (reference.isEmpty) {
      throw const FormatException('This code has no readable modules.');
    }
    final fraction =
        reference.map((b) => b.width).where((v) => v > 0).reduce(math.min) /
        1000;
    final extent = options.matrix ? math.min(width, availableH) : width;
    final contentWidth = extent / (1 + 2 * options.margin * fraction);
    final module = contentWidth * fraction;
    final padding = options.margin * module;
    final contentHeight =
        options.matrix ? contentWidth : math.max(1.0, availableH - 2 * padding);
    final x = (width - contentWidth) / 2, y = (availableH - contentHeight) / 2;
    final bars =
        encoder(options)
            .make(
              value,
              width: contentWidth,
              height: contentHeight,
              drawText: false,
            )
            .whereType<BarcodeBar>()
            .where((b) => b.black)
            .map(
              (b) => BarcodeBar(
                left: x + b.left,
                top: y + b.top,
                width: b.width,
                height: b.height,
                black: true,
              ),
            )
            .toList();
    return CodeDrawing(
      bars,
      options.label ? (label ?? value) : '',
      font,
      availableH + font * .95,
      module,
    );
  }

  static String color(int value) =>
      '#${(value & 0xffffff).toRadixString(16).padLeft(6, '0')}';
  static String escape(String text) => const HtmlEscape().convert(text);
  static String fragment(
    String value,
    CodeOptions options,
    double width,
    double height,
    int foreground, {
    String? label,
    String? logoData,
  }) {
    final d = drawing(value, options, width, height, label: label);
    final b = StringBuffer(
      '<rect width="$width" height="$height" fill="${color(options.background)}"/>',
    );
    b.write('<g fill="${color(foreground)}" shape-rendering="crispEdges">');
    for (final bar in d.bars) {
      b.write(
        '<rect x="${bar.left}" y="${bar.top}" width="${bar.width}" height="${bar.height}"/>',
      );
    }
    b.write('</g>');
    if (options.kind == 'qr' && logoData != null) {
      final size = math.min(width, height) * .16,
          x = (width - size) / 2,
          y = (height - (options.label ? d.fontSize * 1.6 : 0) - size) / 2;
      b.write(
        '<rect x="${x - 2}" y="${y - 2}" width="${size + 4}" height="${size + 4}" fill="${color(options.background)}"/><image x="$x" y="$y" width="$size" height="$size" href="$logoData"/>',
      );
    }
    if (d.label.isNotEmpty) {
      b.write(
        '<text x="${width / 2}" y="${d.labelY}" text-anchor="middle" font-family="Inter" font-size="${d.fontSize}" fill="${color(foreground)}">${escape(d.label)}</text>',
      );
    }
    return b.toString();
  }
}

Map<String, List<String>> validateCodeProject(Map<String, dynamic> json) =>
    CodeService.validate(Project.fromJson(json));

Map<String, dynamic> makeCodeRows(Map<String, dynamic> args) {
  final values = <String>[];
  if (args['mode'] == 'paste') {
    values.addAll(
      (args['text'] as String)
          .split(RegExp(r'\r?\n'))
          .map((v) => v.trim())
          .where((v) => v.isNotEmpty),
    );
    if (values.isEmpty) {
      throw const FormatException('Paste at least one value, one per line.');
    }
    if (values.length > 100000) {
      throw const FormatException('Import at most 100,000 values per project.');
    }
  } else {
    final count = args['count'] as int,
        start = BigInt.tryParse(args['start'] as String);
    if (count < 1 || count > 100000 || start == null || start < BigInt.zero) {
      throw const FormatException(
        'Use a nonnegative start and a count from 1 to 100,000.',
      );
    }
    final padding = (args['padding'] as int).clamp(0, 32),
        prefix = args['prefix'] as String;
    for (var i = 0; i < count; i++) {
      values.add(
        '$prefix${(start + BigInt.from(i)).toString().padLeft(padding, '0')}',
      );
    }
  }
  final stamp = newId();
  return {
    'headers': ['Code'],
    'rows': [
      for (var i = 0; i < values.length; i++)
        Recipient(id: '${stamp}_$i', cells: {'Code': values[i]}).toJson(),
    ],
  };
}
