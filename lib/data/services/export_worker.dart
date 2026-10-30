import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:archive/archive_io.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'dart:convert';
import 'dart:math' as math;
import '../../domain/entities/project.dart';
import '../../core/utils/variables.dart';
import 'code_service.dart';
import 'code_scan.dart';

class ExportCancelled implements Exception {
  const ExportCancelled();
}

/// One worker per export, reused for all pages and packaging tasks.
class ExportWorker {
  ReceivePort? _events, _exit;
  Completer<void>? _stopped;
  Object? _failure;
  Isolate? _isolate;
  SendPort? _commands;
  Completer<void>? _ready;
  Completer<Object?>? _job;
  bool _closed = false;

  Future<void> run(String task, Map<String, dynamic> args) async {
    await request(task, args);
  }

  Future<Object?> request(String task, Map<String, dynamic> args) async {
    if (_closed) throw const ExportCancelled();
    if (_failure != null) throw _failure!;
    if (_ready == null) {
      _ready = Completer<void>();
      final events = _events = ReceivePort();
      final exit = _exit = ReceivePort();
      _stopped = Completer<void>();
      exit.listen((_) {
        if (!_stopped!.isCompleted) _stopped!.complete();
        exit.close();
        if (!_closed) {
          _failure = StateError('Export worker stopped unexpectedly');
          if (!_ready!.isCompleted) _ready!.completeError(_failure!);
          _job?.completeError(_failure!);
          _job = null;
        }
      });
      events.listen((message) {
        if (message is SendPort) {
          _commands = message;
          if (!_ready!.isCompleted) _ready!.complete();
        } else if (message is List && message.first == 'done') {
          _job?.complete(message.length > 1 ? message[1] : null);
          _job = null;
        } else {
          final error = StateError('Export worker failed: $message');
          if (!_ready!.isCompleted) _ready!.completeError(error);
          _job?.completeError(error);
          _job = null;
        }
      });
      unawaited(
        Isolate.spawn(
              _exportWorkerMain,
              events.sendPort,
              onError: events.sendPort,
              onExit: exit.sendPort,
              debugName: 'Bulk Image export',
            )
            .then((spawned) {
              if (_closed) {
                spawned.kill(priority: Isolate.immediate);
              } else {
                _isolate = spawned;
              }
            })
            .catchError((Object e, StackTrace stack) {
              _failure = e;
              if (!_ready!.isCompleted) _ready!.completeError(e, stack);
              if (!_stopped!.isCompleted) _stopped!.complete();
              exit.close();
            }),
      );
    }
    await _ready!.future;
    if (_failure != null) throw _failure!;
    if (_closed) throw const ExportCancelled();
    if (_job != null) throw StateError('An export task is already running');
    final job = _job = Completer<Object?>();
    _commands!.send([task, args]);
    return await job.future;
  }

  Future<void> dispose() async {
    close();
    await _stopped?.future;
    _exit?.close();
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _isolate?.kill(priority: Isolate.immediate);
    _events?.close();
    if (_ready != null && !_ready!.isCompleted) {
      _ready!.completeError(const ExportCancelled());
    }
    _job?.completeError(const ExportCancelled());
    _job = null;
  }
}

Future<void> _exportWorkerMain(SendPort events) async {
  final commands = ReceivePort();
  events.send(commands.sendPort);
  await for (final message in commands) {
    try {
      final task = message[0] as String;
      final args = Map<String, dynamic>.from(message[1]);
      Object? result;
      switch (task) {
        case 'scan':
          result = await scanCode(args);
        case 'code-svg':
          await File(
            args['path'],
          ).writeAsString(await codeOnlySvg(args), flush: true);
        case 'text':
          await File(args['path']).writeAsString(args['text'], flush: true);
        case 'raster':
          await encodeRaster(args);
        case 'pdf':
          await writePdf(args);
        case 'zip':
          await zipFiles(args);
        default:
          throw ArgumentError('Unknown export task: $task');
      }
      events.send(['done', result]);
    } catch (e, stack) {
      events.send(['error', e.toString(), stack.toString()]);
    }
  }
}

Future<void> encodeRaster(Map<String, dynamic> args) async {
  final image = img.Image.fromBytes(
    width: args['width'],
    height: args['height'],
    bytes: (args['rgba'] as TransferableTypedData).materialize(),
    numChannels: 4,
  );
  final bytes =
      args['jpg'] == true
          ? img.encodeJpg(image, quality: args['quality'])
          : img.PngEncoder(
            level: 1,
            pixelDimensions:
                args['xPpm'] != null
                    ? img.PngPhysicalPixelDimensions(
                      xPxPerUnit: args['xPpm'] as int,
                      yPxPerUnit: args['yPpm'] as int,
                      unitSpecifier: img.PngPhysicalPixelDimensions.unitMeter,
                    )
                    : args['dpi'] == null
                    ? null
                    : img.PngPhysicalPixelDimensions.dpi(args['dpi'] as int),
          ).encode(image);
  await File(args['path']).writeAsBytes(bytes, flush: true);
}

/// The pinned PDF SVG reader expects four channels for embedded image data.
/// Normalize RGB/JPEG/palette images here while preserving vector code modules.
String pdfCompatibleSvg(
  String svg,
) => svg.replaceAllMapped(RegExp(r'data:image/(?:png|jpe?g);base64,([^"\s]+)'), (
  match,
) {
  final image = img.decodeImage(base64Decode(match[1]!));
  if (image == null) {
    throw const FormatException(
      'An embedded image cannot be read. Re-import it.',
    );
  }
  if (image.numChannels == 4 && !image.hasPalette) return match[0]!;
  return 'data:image/png;base64,${base64Encode(img.encodePng(image.convert(numChannels: 4), level: 1))}';
});

Future<void> writePdf(Map<String, dynamic> args) async {
  final document = pw.Document();
  final layout =
      args['layout'] == null
          ? null
          : CodeLayout.fromJson(Map<String, dynamic>.from(args['layout']));
  if (layout?.error != null) throw FormatException(layout!.error!);
  final format =
      layout == null
          ? PdfPageFormat(args['width'], args['height'], marginAll: 0)
          : PdfPageFormat(
            layout.pageWidth * 72 / 25.4,
            layout.pageHeight * 72 / 25.4,
            marginAll: 0,
          );
  final files = args['paths'] as List<String>;
  final capacity = layout?.capacity ?? 1;
  for (var offset = 0; offset < files.length; offset += capacity) {
    final cells = <pw.Widget>[];
    for (var i = 0; i < capacity && offset + i < files.length; i++) {
      final file = files[offset + i];
      final w = layout == null ? format.width : layout.widthMm * 72 / 25.4;
      final h = layout == null ? format.height : layout.heightMm * 72 / 25.4;
      final content =
          file.endsWith('.svg')
              ? pw.SvgImage(
                svg: pdfCompatibleSvg(await File(file).readAsString()),
                width: w,
                height: h,
                fit: pw.BoxFit.contain,
              )
              : pw.Image(
                pw.MemoryImage(await File(file).readAsBytes()),
                width: w,
                height: h,
                fit: pw.BoxFit.contain,
              );
      final x =
          layout?.layout == 'sheet'
              ? (layout!.margin +
                      (i % layout.columns) * (layout.widthMm + layout.gapX)) *
                  72 /
                  25.4
              : 0.0;
      final y =
          layout?.layout == 'sheet'
              ? (layout!.margin +
                      (i ~/ layout.columns) * (layout.heightMm + layout.gapY)) *
                  72 /
                  25.4
              : 0.0;
      cells.add(
        pw.Positioned(
          left: x,
          top: y,
          child: pw.SizedBox(width: w, height: h, child: content),
        ),
      );
    }
    document.addPage(
      pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Stack(children: cells),
      ),
    );
  }
  await File(args['path']).writeAsBytes(await document.save(), flush: true);
}

Future<String> codeOnlySvg(Map<String, dynamic> args) async {
  final p = Project.fromJson(Map<String, dynamic>.from(args['project']));
  final row = Recipient.fromJson(Map<String, dynamic>.from(args['row']));
  final index = args['index'] as int;
  final width = (args['width'] as num).toDouble(),
      height = (args['height'] as num).toDouble();
  final scale = math.min(width / p.ratio, height),
      w = p.ratio * scale,
      h = scale;
  final svgWidth =
      args['widthMm'] == null
          ? '$width'
          : '${(args['widthMm'] as num).toStringAsFixed(6)}mm';
  final svgHeight =
      args['heightMm'] == null
          ? '$height'
          : '${(args['heightMm'] as num).toStringAsFixed(6)}mm';
  final b = StringBuffer(
    '<svg xmlns="http://www.w3.org/2000/svg" width="$svgWidth" height="$svgHeight" viewBox="0 0 $width $height"><rect width="$width" height="$height" fill="white"/><g transform="translate(${(width - w) / 2} ${(height - h) / 2})">',
  );
  for (final l in p.layersFor(row.id)) {
    String? logo;
    if (l.code.logoPath.isNotEmpty && l.code.kind == 'qr') {
      final ext =
          l.code.logoPath.toLowerCase().endsWith('.png') ? 'png' : 'jpeg';
      logo =
          'data:image/$ext;base64,${base64Encode(await File(l.code.logoPath).readAsBytes())}';
    }
    final lw = l.w * w, lh = l.h * h;
    b.write(
      '<g opacity="${l.opacity}" transform="translate(${(l.x + l.w / 2) * w} ${(l.y + l.h / 2) * h}) rotate(${l.angle * 180 / math.pi}) scale(${l.flipX ? -1 : 1} ${l.flipY ? -1 : 1}) translate(${-lw / 2} ${-lh / 2})">',
    );
    b.write(
      CodeService.fragment(
        CodeService.resolve(l, p, row, index),
        l.code,
        lw,
        lh,
        l.color,
        logoData: logo,
        label:
            l.code.labelText.isEmpty
                ? null
                : Variables.resolve(l.code.labelText, row.cells, index, p.name),
      ),
    );
    b.write('</g>');
  }
  b.write('</g></svg>');
  return b.toString();
}

Future<void> zipFiles(Map<String, dynamic> args) async {
  final encoder = ZipFileEncoder()..create(args['path']);
  try {
    for (final path in args['paths'] as List<String>) {
      // PNG/JPG/PDF are compressed already. Stream one file at a time.
      await encoder.addFile(File(path), null, ZipFileEncoder.STORE);
    }
  } finally {
    await encoder.close();
  }
}
