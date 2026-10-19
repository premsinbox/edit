import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive_io.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;

import '../core/constants/app_constants.dart';
import '../core/utils/file_sanitizer.dart';
import '../data/models/certificate_project.dart';
import '../data/models/certificate_element.dart';
import '../data/models/export_options.dart';
import 'certificate_painter.dart';
import 'text_template_engine.dart';

class ExportEngine {
  ExportEngine({required this.project, required this.images});

  final CertificateProject project;
  final Map<String, ui.Image> images;

  Future<ExportResult> export({
    required ExportOptions options,
    required List<int> pageIndexes,
    required ValueChanged<ExportProgress> onProgress,
    bool Function()? shouldCancel,
  }) async {
    if (pageIndexes.isEmpty) throw StateError('No active data rows to export.');
    if (pageIndexes.any(
      (index) => index < 0 || index >= project.activeRows.length,
    )) {
      throw StateError('The data changed. Select the images again.');
    }
    final docs = await getApplicationDocumentsDirectory();
    final output = Directory(
      p.join(
        docs.path,
        AppConstants.projectsFolder,
        'exports',
        project.id,
        DateTime.now().microsecondsSinceEpoch.toString(),
      ),
    );
    await output.create(recursive: true);
    final created = <File>[];
    final failures = <String>[];
    final usedNames = <String>{};

    if (options.format == ExportFormat.pdf && !options.onePdfPerCertificate) {
      for (
        var chunkStart = 0;
        chunkStart < pageIndexes.length;
        chunkStart += AppConstants.pdfSplitEvery
      ) {
        final chunk =
            pageIndexes
                .skip(chunkStart)
                .take(AppConstants.pdfSplitEvery)
                .toList();
        final document = pw.Document();
        var renderedPages = 0;
        for (var i = 0; i < chunk.length; i++) {
          if (shouldCancel?.call() ?? false) {
            return ExportResult(
              createdFiles: created,
              failures: failures,
              cancelled: true,
            );
          }
          final page = chunk[i];
          try {
            final png = await _renderPng(page, options.dpi);
            final image = pw.MemoryImage(png);
            document.addPage(
              pw.Page(
                pageFormat: pdf.PdfPageFormat(
                  project.pageSize.width * 72 / 150,
                  project.pageSize.height * 72 / 150,
                ),
                build: (_) => pw.Center(child: pw.Image(image)),
              ),
            );
            renderedPages++;
          } catch (error) {
            failures.add('Page ${page + 1}: $error');
          }
          onProgress(ExportProgress(i + chunkStart + 1, pageIndexes.length));
        }
        if (renderedPages == 0) continue;
        final file = File(
          p.join(
            output.path,
            '${_filename(options, chunk.first, usedNames)}_${chunkStart ~/ AppConstants.pdfSplitEvery + 1}.pdf',
          ),
        );
        await file.writeAsBytes(await document.save(), flush: true);
        created.add(file);
      }
    } else {
      for (var i = 0; i < pageIndexes.length; i++) {
        if (shouldCancel?.call() ?? false) {
          return ExportResult(
            createdFiles: created,
            failures: failures,
            cancelled: true,
          );
        }
        final page = pageIndexes[i];
        try {
          final png = await _renderPng(page, options.dpi);
          final name = _filename(options, page, usedNames);
          final file = switch (options.format) {
            ExportFormat.png => await _writeBytes(output, '$name.png', png),
            ExportFormat.jpg => await _writeJpg(
              output,
              '$name.jpg',
              png,
              options.quality,
            ),
            ExportFormat.pdf => await _writeSinglePdf(output, '$name.pdf', png),
          };
          created.add(file);
        } catch (error) {
          failures.add('Page ${page + 1}: $error');
        }
        onProgress(ExportProgress(i + 1, pageIndexes.length));
      }
    }

    if (options.zipBundle && created.isNotEmpty) {
      final zip = File(
        p.join(output.path, '${FileSanitizer.clean(project.name)}_bundle.zip'),
      );
      final encoder = ZipFileEncoder();
      encoder.create(zip.path);
      try {
        for (final file in created) {
          await encoder.addFile(file);
        }
      } finally {
        await encoder.close();
      }
      created.add(zip);
    }
    return ExportResult(createdFiles: created, failures: failures);
  }

  Future<Uint8List> _renderPng(int pageIndex, int dpi) async {
    final painter = CertificatePainter(
      project: project,
      pageIndex: pageIndex,
      images: images,
    );
    final background = painter.backgroundForPage(
      project.activeRows[pageIndex],
      pageIndex,
    );
    if (background?.path != null && !images.containsKey(background!.path)) {
      throw StateError(
        'Master image is unavailable. Add it again before exporting.',
      );
    }
    for (final element in CertificatePainter.elementsForPage(
      project,
      pageIndex,
    )) {
      if (!element.hidden &&
          (element.type == CertificateElementType.image ||
              element.type == CertificateElementType.signature) &&
          element.assetPath != null &&
          !images.containsKey(element.assetPath)) {
        throw StateError(
          'An artwork image is unavailable. Replace it before exporting.',
        );
      }
    }
    final scale = dpi / 150;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final pageSize = project.pageSize;
    canvas.scale(scale);
    CertificatePainter(
      project: project,
      pageIndex: pageIndex,
      images: images,
    ).paintRaw(canvas);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(
        (pageSize.width * scale).round(),
        (pageSize.height * scale).round(),
      );
      try {
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData == null) throw StateError('Could not encode this image.');
        return byteData.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  Future<File> _writeBytes(
    Directory output,
    String name,
    Uint8List bytes,
  ) async {
    final file = File(p.join(output.path, name));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<File> _writeJpg(
    Directory output,
    String name,
    Uint8List png,
    int quality,
  ) async {
    final jpg = await Isolate.run(() {
      final decoded = img.decodePng(png);
      if (decoded == null) {
        throw StateError('Could not encode image');
      }
      return Uint8List.fromList(img.encodeJpg(decoded, quality: quality));
    });
    return _writeBytes(output, name, jpg);
  }

  Future<File> _writeSinglePdf(
    Directory output,
    String name,
    Uint8List png,
  ) async {
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: pdf.PdfPageFormat(
          project.pageSize.width * 72 / 150,
          project.pageSize.height * 72 / 150,
        ),
        build: (_) => pw.Center(child: pw.Image(pw.MemoryImage(png))),
      ),
    );
    return _writeBytes(output, name, await document.save());
  }

  String _filename(
    ExportOptions options,
    int pageIndex,
    Set<String> usedNames,
  ) {
    final rows = project.activeRows;
    final row =
        pageIndex < rows.length ? rows[pageIndex].values : <String, String>{};
    final resolved =
        TextTemplateEngine.resolve(
          template: options.filenamePattern.replaceAll(
            '{project}',
            project.name,
          ),
          row: row,
          index: pageIndex,
        ).text;
    return FileSanitizer.unique(FileSanitizer.clean(resolved), usedNames);
  }
}

class ExportProgress {
  const ExportProgress(this.done, this.total);

  final int done;
  final int total;

  double get fraction => total == 0 ? 0 : done / total;
}

class ExportResult {
  const ExportResult({
    required this.createdFiles,
    required this.failures,
    this.cancelled = false,
  });

  final List<File> createdFiles;
  final List<String> failures;
  final bool cancelled;
}
