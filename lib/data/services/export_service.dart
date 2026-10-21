import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:archive/archive.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/variables.dart';
import 'certificate_renderer.dart';

Future<void> encodeRaster(Map<String, dynamic> args) async {
  final image = img.Image.fromBytes(
    width: args['width'],
    height: args['height'],
    bytes: (args['rgba'] as Uint8List).buffer,
    numChannels: 4,
  );
  final bytes =
      args['jpg'] == true
          ? img.encodeJpg(image, quality: args['quality'])
          : img.encodePng(image);
  await File(args['path']).writeAsBytes(bytes, flush: true);
}

Future<void> writePdf(Map<String, dynamic> args) async {
  final document = pw.Document();
  final format = PdfPageFormat(args['width'], args['height'], marginAll: 0);
  for (final file in args['paths'] as List<String>) {
    final image = pw.MemoryImage(await File(file).readAsBytes());
    document.addPage(
      pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        build:
            (_) => pw.Center(
              child: pw.Image(
                image,
                fit: pw.BoxFit.contain,
                width: format.width,
                height: format.height,
              ),
            ),
      ),
    );
  }
  await File(args['path']).writeAsBytes(await document.save(), flush: true);
}

Future<void> zipFiles(Map<String, dynamic> args) async {
  final archive = Archive();
  for (final path in args['paths'] as List<String>) {
    final bytes = await File(path).readAsBytes();
    archive.addFile(
      ArchiveFile(path.split(Platform.pathSeparator).last, bytes.length, bytes),
    );
  }
  await File(
    args['path'],
  ).writeAsBytes(ZipEncoder().encode(archive)!, flush: true);
}

class ExportSettings {
  String format = 'png', paper = 'Original', filename = '{project}_{Name}_{#}';
  int dpi = 150, quality = 95;
  bool zip = true, selected = false;
}

class ExportResult {
  ExportResult(
    this.files,
    this.failed,
    this.directory, {
    this.cancelled = false,
    this.warning,
  });
  final List<String> files;
  final Map<String, String> failed;
  final String directory;
  final bool cancelled;
  final String? warning;
}

class ExportService {
  bool cancelled = false;
  Future<ExportResult> run(
    Project project,
    List<Recipient> rows,
    ExportSettings settings,
    Directory root,
    void Function(int, int) progress,
  ) async {
    cancelled = false;
    final directory = await Directory(
      '${root.path}/exports/${newId()}',
    ).create(recursive: true);
    final files = <String>[], failed = <String, String>{}, rasters = <String>[];
    final names = UniqueNames();
    final recipientByRaster = <String, String>{};
    final inches = switch (settings.paper) {
      'A4 landscape' => (11.6929, 8.2677),
      'A4 portrait' => (8.2677, 11.6929),
      'Letter' => (8.5, 11.0),
      _ => (
        project.images.isEmpty
            ? 8.0
            : project.images.first.width * project.images.first.crop[2] / 150,
        project.images.isEmpty
            ? 8 / project.ratio
            : project.images.first.height * project.images.first.crop[3] / 150,
      ),
    };
    final width = (inches.$1 * settings.dpi).round(),
        height = (inches.$2 * settings.dpi).round();
    if (width < 1 || height < 1 || width * height > 65000000) {
      throw const FormatException(
        'This canvas is too large. Choose a lower DPI or A4 size.',
      );
    }

    for (var i = 0; i < rows.length; i++) {
      if (cancelled) {
        break;
      }
      final row = rows[i];
      Map<String, ui.Image> images = {};
      try {
        final index = project.activeRows.indexWhere((r) => r.id == row.id);
        images = await ImageCacheService.load(
          project,
          size: width,
          row: row,
          index: index,
          cache: false,
        );
        final missing =
            project
                .layersFor(row.id)
                .expand((l) => Variables.missing(l.text, project.headers))
                .toSet();
        if (missing.isNotEmpty) {
          throw FormatException('Missing columns: ${missing.join(', ')}');
        }
        if (backgroundFor(project, row, index) == null) {
          throw const FormatException('No background matches this recipient.');
        }
        final background = backgroundFor(project, row, index)!;
        if (!images.containsKey(background.path)) {
          throw const FormatException(
            'The background image is missing or unreadable. Re-import it.',
          );
        }
        for (final layer in project
            .layersFor(row.id)
            .where((l) => l.type == 'image' || l.type == 'signature')) {
          final artwork =
              layer.column.isEmpty ? layer.path : row.cells[layer.column] ?? '';
          if (!images.containsKey(artwork)) {
            throw FormatException(
              'Artwork is missing or unreadable: ${layer.column.isEmpty ? layer.path : layer.column}',
            );
          }
        }
        for (final layer in project
            .layersFor(row.id)
            .where((l) => l.type == 'qr')) {
          final value = Variables.resolve(
            layer.text,
            row.cells,
            index,
            project.name,
          );
          if (QrValidator.validate(
                data: value.isEmpty ? ' ' : value,
                version: QrVersions.auto,
              ).status !=
              QrValidationStatus.valid) {
            throw const FormatException('QR content is too long or invalid.');
          }
        }
        final name = names.take(
          Variables.resolve(settings.filename, row.cells, index, project.name),
        );
        final isPdf = settings.format.startsWith('pdf');
        final path =
            '${directory.path}/$name.${settings.format == 'jpg' ? 'jpg' : 'png'}';
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        final size = Size(width.toDouble(), height.toDouble());
        final target =
            applyBoxFit(
              BoxFit.contain,
              Size(project.ratio, 1),
              size,
            ).destination;
        final offset = Offset(
          (width - target.width) / 2,
          (height - target.height) / 2,
        );
        canvas.drawColor(Colors.white, BlendMode.src);
        canvas.translate(offset.dx, offset.dy);
        CertificatePainter(
          project: project,
          row: row,
          index: index,
          images: images,
        ).paint(canvas, target);
        final picture = recorder.endRecording();
        final image = await picture.toImage(width, height);
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        image.dispose();
        picture.dispose();
        if (cancelled) {
          break;
        }
        await compute(encodeRaster, {
          'width': width,
          'height': height,
          'rgba': bytes!.buffer.asUint8List(),
          'jpg': settings.format == 'jpg',
          'quality': settings.quality,
          'path': path,
        });
        if (isPdf) {
          if (settings.format == 'pdf-single') {
            final pdfPath = '${directory.path}/$name.pdf';
            await compute(writePdf, {
              'paths': [path],
              'path': pdfPath,
              'width': inches.$1 * 72,
              'height': inches.$2 * 72,
            });
            files.add(pdfPath);
            await File(path).delete();
          } else {
            rasters.add(path);
            recipientByRaster[path] = row.id;
          }
        } else {
          files.add(path);
        }
      } catch (e) {
        failed[row.id] = e.toString();
      } finally {
        for (final image in images.values) {
          image.dispose();
        }
      }
      progress(i + 1, rows.length);
      await Future<void>.delayed(Duration.zero);
    }
    if (settings.format == 'pdf' && rasters.isNotEmpty) {
      for (var i = 0; i < rasters.length; i += 150) {
        if (cancelled) {
          break;
        }
        final chunk = rasters.sublist(i, (i + 150).clamp(0, rasters.length));
        final path =
            '${directory.path}/${sanitizeFilename(project.name)}_volume_${i ~/ 150 + 1}.pdf';
        try {
          await compute(writePdf, {
            'paths': chunk,
            'path': path,
            'width': inches.$1 * 72,
            'height': inches.$2 * 72,
          });
          files.add(path);
        } catch (e) {
          for (final raster in chunk) {
            failed[recipientByRaster[raster]!] = 'PDF packaging failed: $e';
          }
          if (await File(path).exists()) {
            await File(path).delete();
          }
        }
      }
    }
    for (final path in rasters) {
      await File(path).delete();
    }
    if (settings.zip && files.isNotEmpty && !cancelled) {
      final path = '${directory.path}/${sanitizeFilename(project.name)}.zip';
      try {
        await compute(zipFiles, {'paths': files, 'path': path});
        return ExportResult([path], failed, directory.path);
      } catch (e) {
        if (await File(path).exists()) {
          await File(path).delete();
        }
        return ExportResult(
          files,
          failed,
          directory.path,
          warning:
              'ZIP packaging failed. Individual output files are available: $e',
        );
      }
    }
    return ExportResult(files, failed, directory.path, cancelled: cancelled);
  }
}
