import 'dart:io';
import 'dart:ui' as ui;
import 'dart:isolate';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/variables.dart';
import '../../core/utils/output_names.dart';
import 'certificate_renderer.dart';
import 'export_worker.dart';
import 'package:flutter/foundation.dart';
import 'code_service.dart';
import 'vector_page_renderer.dart';

class ExportSettings {
  String format = 'png', paper = 'Original', filename = '';
  int longEdge = 0;
  int dpi = 150, quality = 95;
  bool zip = true, selected = false, scanEach = false;
  bool customSize = false;
  double customWidth = 0, customHeight = 0;
  String unit = 'mm';
}

class ExportResult {
  ExportResult(
    this.files,
    this.failed,
    this.directory, {
    this.cancelled = false,
    this.warning,
    this.completedRows = const {},
    this.pageFiles = const [],
  });
  final List<String> files;
  final List<String> pageFiles;
  final Map<String, String> failed;
  final String directory;
  final bool cancelled;
  final String? warning;
  final Set<String> completedRows;
  static ExportResult mergeRetry(ExportResult previous, ExportResult current) {
    final failed = {...previous.failed, ...current.failed};
    for (final id in current.completedRows) {
      failed.remove(id);
    }
    return ExportResult(
      [...previous.files, ...current.files],
      failed,
      current.directory,
      cancelled: current.cancelled,
      warning: current.warning,
      completedRows: {...previous.completedRows, ...current.completedRows},
      pageFiles: [...previous.pageFiles, ...current.pageFiles],
    );
  }
}

class ExportService {
  bool _cancelled = false;
  ExportWorker? _worker;
  bool get cancelled => _cancelled;
  set cancelled(bool value) {
    _cancelled = value;
    if (value) _worker?.close();
  }

  Future<ExportResult> run(
    Project project,
    List<Recipient> rows,
    ExportSettings settings,
    Directory root,
    void Function(int, int) progress, {
    void Function(String)? onStage,
  }) async {
    if (!['png', 'jpg', 'pdf', 'pdf-single', 'svg'].contains(settings.format)) {
      throw const FormatException(
        'Choose PNG, JPG, SVG or PDF as the file format.',
      );
    }
    if (rows.isEmpty) {
      throw const FormatException('Choose at least one page to export.');
    }
    final active = project.activeRows,
        requested = rows.map((r) => r.id).toSet();
    final available = active.map((r) => r.id).toSet();
    if (requested.any((id) => !available.contains(id))) {
      throw const FormatException(
        'A selected page is unavailable. Select the pages again.',
      );
    }
    rows = active.where((r) => requested.contains(r.id)).toList();
    if (settings.customSize &&
        (settings.customWidth <= 0 ||
            settings.customHeight <= 0 ||
            !settings.customWidth.isFinite ||
            !settings.customHeight.isFinite)) {
      throw const FormatException('Enter a positive custom width and height.');
    }
    if (settings.dpi <= 0 || settings.quality < 1 || settings.quality > 100) {
      throw const FormatException(
        'Choose a valid resolution and image quality.',
      );
    }
    cancelled = false;
    final worker = _worker = ExportWorker();
    final images = <String, ui.Image>{};
    final partials = <String>{};
    try {
      final directory = await Directory(
        '${root.path}/exports/${newId()}',
      ).create(recursive: true);
      final files = <String>[],
          failed = <String, String>{},
          rasters = <String>[];
      final codePdf =
          project.isCodeGeneration && settings.format.startsWith('pdf');
      final names = UniqueNames();
      final completedRows = <String>{};
      final recipientByRaster = <String, String>{};
      if (project.isCodeGeneration && project.codeLayout.error != null) {
        throw FormatException(project.codeLayout.error!);
      }
      onStage?.call('Validating code data…');
      final codeErrors = await compute(validateCodeProject, project.toJson());
      final inches = ExportDimensions.inches(project, settings);
      final printedCell =
          codePdf && project.codeLayout.fitToPage
              ? project.codeLayout.cell(0)
              : null;
      final pixels =
          printedCell == null
              ? ExportDimensions.pixels(project, settings)
              : (
                (printedCell.width * settings.dpi / 25.4).round(),
                (printedCell.height * settings.dpi / 25.4).round(),
              );
      final width = pixels.$1, height = pixels.$2;
      final outputNames = OutputNames.all(project);
      final codeTemplate = project.toJson();
      codeTemplate['rows'] = [];
      codeTemplate['overrides'] = {};
      final activeRows = project.activeRows;
      final indices = {
        for (var i = 0; i < activeRows.length; i++) activeRows[i].id: i,
      };
      final bundleName = sanitizeFilename(
        project.sourceName.isEmpty ? project.name : OutputNames.base(project),
      );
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
        final slot = codePdf ? rasters.length : null;
        if (codePdf) rasters.add('');
        try {
          if (codeErrors.containsKey(row.id)) {
            throw FormatException(codeErrors[row.id]!.join(' '));
          }
          onStage?.call('Rendering page ${i + 1} of ${rows.length}');
          await Future<void>.delayed(Duration.zero);
          if (cancelled) break;
          final index = indices[row.id] ?? i;
          final needed = ImageCacheService.pathsFor(
            project,
            row: row,
            index: index,
          );
          for (final path
              in images.keys.where((p) => !needed.contains(p)).toList()) {
            images.remove(path)!.dispose();
          }
          images.addAll(
            await ImageCacheService.load(
              project,
              size: width > height ? width : height,
              row: row,
              index: index,
              cache: false,
              reuse: images,
            ),
          );
          if (cancelled) break;
          final missing =
              project
                  .layersFor(row.id)
                  .where((l) => l.type == 'text' || l.type == 'qr')
                  .expand((l) => Variables.missing(l.text, project.headers))
                  .toSet();
          if (missing.isNotEmpty) {
            throw FormatException('Missing columns: ${missing.join(', ')}');
          }
          if (!project.isCodeGeneration &&
              backgroundFor(project, row, index) == null) {
            throw const FormatException(
              'No background matches this recipient.',
            );
          }
          final background = backgroundFor(project, row, index);
          if (!project.isCodeGeneration &&
              !images.containsKey(background?.path)) {
            throw const FormatException(
              'The background image is missing or unreadable. Re-import it.',
            );
          }
          for (final layer in project
              .layersFor(row.id)
              .where(
                (l) =>
                    l.isCode &&
                    l.code.kind == 'qr' &&
                    l.code.logoPath.isNotEmpty,
              )) {
            if (!images.containsKey(layer.code.logoPath)) {
              throw const FormatException(
                'The QR logo is missing or unreadable. Re-import or remove it in Code options.',
              );
            }
          }
          for (final layer in project
              .layersFor(row.id)
              .where((l) => l.isArtwork)) {
            final artwork =
                layer.column.isEmpty
                    ? layer.path
                    : row.cells[layer.column] ?? '';
            if (!images.containsKey(artwork)) {
              throw FormatException(
                'Artwork is missing or unreadable: ${layer.column.isEmpty ? layer.path : layer.column}',
              );
            }
          }
          for (final layer in project
              .layersFor(row.id)
              .where((l) => l.type == 'qr' && !l.code.enabled)) {
            final value = Variables.resolve(
              layer.text,
              row.cells,
              index,
              project.name,
            );
            if (value.trim().isEmpty) {
              throw const FormatException(
                'QR content is empty for this recipient.',
              );
            }
            if (QrValidator.validate(
                  data: value,
                  version: QrVersions.auto,
                ).status !=
                QrValidationStatus.valid) {
              throw const FormatException('QR content is too long or invalid.');
            }
          }
          final name = names.take(
            settings.filename.isEmpty
                ? outputNames[row.id] ?? OutputNames.label(project, row, index)
                : Variables.resolve(
                  settings.filename,
                  row.cells,
                  index,
                  project.name,
                ),
          );
          final isPdf = settings.format.startsWith('pdf');
          final layers = project.layersFor(row.id);
          final vector =
              settings.format == 'svg' ||
              isPdf &&
                  (project.isCodeGeneration ||
                      layers.any(
                        (l) =>
                            l.isCode && (l.type == 'barcode' || l.code.enabled),
                      ));
          final path =
              '${directory.path}/$name.${vector
                  ? 'svg'
                  : settings.format == 'jpg'
                  ? 'jpg'
                  : 'png'}';
          if ((settings.scanEach ||
                  project.isCodeGeneration && project.codeLayout.scanEach) &&
              layers.any((l) => l.isCode)) {
            onStage?.call('Scan-checking page ${i + 1} of ${rows.length}');
            final target =
                applyBoxFit(
                  BoxFit.contain,
                  Size(project.ratio, 1),
                  codePdf
                      ? Size(
                        project.codeLayout.cell(0).width * settings.dpi / 25.4,
                        project.codeLayout.cell(0).height * settings.dpi / 25.4,
                      )
                      : Size(width.toDouble(), height.toDouble()),
                ).destination;
            for (final layer in layers.where((l) => l.isCode)) {
              final check =
                  await worker.request('scan', {
                        'layer': layer.toJson(),
                        'value': CodeService.resolve(
                          layer,
                          project,
                          row,
                          index,
                        ),
                        'width': target.width * layer.w,
                        'height': target.height * layer.h,
                      })
                      as Map;
              if (check['ok'] != true) throw FormatException(check['message']);
            }
          }
          if (vector) {
            partials.add(path);
            if (layers.every((l) => l.isCode) && project.images.isEmpty) {
              await worker.run('code-svg', {
                'project': {
                  ...codeTemplate,
                  'overrides': {row.id: project.overrides[row.id] ?? {}},
                },
                'row': row.toJson(),
                'index': index,
                'width': width,
                'height': height,
                'widthMm': inches.$1 * 25.4,
                'heightMm': inches.$2 * 25.4,
                'path': path,
              });
            } else {
              final svg = await vectorPage(
                project,
                row,
                index,
                width,
                height,
                images,
                widthMm: inches.$1 * 25.4,
                heightMm: inches.$2 * 25.4,
              );
              await worker.run('text', {'path': path, 'text': svg});
            }
          } else {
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
            ui.Image? image;
            ByteData? bytes;
            try {
              image = await picture.toImage(width, height);
              bytes = await image.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              );
            } finally {
              image?.dispose();
              picture.dispose();
            }
            if (cancelled) {
              break;
            }
            onStage?.call('Encoding page ${i + 1} of ${rows.length}');
            partials.add(path);
            final pixels = TransferableTypedData.fromList([
              bytes!.buffer.asUint8List(
                bytes.offsetInBytes,
                bytes.lengthInBytes,
              ),
            ]);
            bytes = null;
            await worker.run('raster', {
              'width': width,
              'height': height,
              'rgba': pixels,
              'jpg': settings.format == 'jpg',
              'quality': settings.quality,
              'dpi': settings.dpi,
              if (settings.longEdge > 0)
                'xPpm': (width / (inches.$1 * .0254)).round(),
              if (settings.longEdge > 0)
                'yPpm': (height / (inches.$2 * .0254)).round(),
              'path': path,
            });
          }
          if (isPdf) {
            if (settings.format == 'pdf-single' && !codePdf) {
              final pdfPath = '${directory.path}/$name.pdf';
              onStage?.call('Building PDF ${i + 1} of ${rows.length}');
              partials.add(pdfPath);
              await worker.run('pdf', {
                'paths': [path],
                'path': pdfPath,
                'width': inches.$1 * 72,
                'height': inches.$2 * 72,
              });
              files.add(pdfPath);
              completedRows.add(row.id);
              partials.remove(pdfPath);
              await File(path).delete();
            } else {
              if (slot != null) {
                rasters[slot] = path;
              } else {
                rasters.add(path);
              }
              recipientByRaster[path] = row.id;
            }
          } else {
            files.add(path);
            completedRows.add(row.id);
          }
          partials.remove(path);
        } on ExportCancelled {
          break;
        } catch (e) {
          failed[row.id] = e.toString();
        }
        progress(i + 1, rows.length);
        await Future<void>.delayed(Duration.zero);
      }
      if ((settings.format == 'pdf' || codePdf) &&
          rasters.any((p) => p.isNotEmpty)) {
        final volumeSize =
            codePdf && settings.format == 'pdf-single'
                ? project.codeLayout.capacity
                : project.isCodeGeneration
                ? mathVolume(
                  ExportDimensions.pdfPagesPerVolume(width, height),
                  project.codeLayout.capacity,
                )
                : ExportDimensions.pdfPagesPerVolume(width, height);
        for (var i = 0; i < rasters.length; i += volumeSize) {
          if (cancelled) {
            break;
          }
          final chunk = rasters.sublist(
            i,
            (i + volumeSize).clamp(0, rasters.length),
          );
          if (chunk.every((p) => p.isEmpty)) continue;
          final path =
              '${directory.path}/${bundleName}_${settings.format == 'pdf-single' ? 'page' : 'volume'}_${i ~/ volumeSize + 1}.pdf';
          try {
            onStage?.call('Building PDF volume ${i ~/ volumeSize + 1}');
            partials.add(path);
            await worker.run('pdf', {
              'paths': chunk,
              'path': path,
              'width': inches.$1 * 72,
              'height': inches.$2 * 72,
              if (project.isCodeGeneration)
                'layout': project.codeLayout.toJson(),
            });
            files.add(path);
            completedRows.addAll(
              chunk
                  .where((p) => p.isNotEmpty)
                  .map((p) => recipientByRaster[p]!),
            );
            partials.remove(path);
          } on ExportCancelled {
            break;
          } catch (e) {
            for (final raster in chunk.where((p) => p.isNotEmpty)) {
              failed[recipientByRaster[raster]!] = 'PDF packaging failed: $e';
            }
            if (await File(path).exists()) {
              await File(path).delete();
            }
          }
        }
      }
      for (final path in rasters.where((p) => p.isNotEmpty)) {
        await File(path).delete();
      }
      if (settings.zip && files.isNotEmpty && !cancelled) {
        final path = '${directory.path}/$bundleName.zip';
        try {
          onStage?.call('Packaging ZIP');
          partials.add(path);
          await worker.run('zip', {'paths': files, 'path': path});
          partials.remove(path);
          return ExportResult(
            [path],
            failed,
            directory.path,
            completedRows: completedRows,
            pageFiles: List.of(files),
          );
        } on ExportCancelled {
          return ExportResult(
            files,
            failed,
            directory.path,
            cancelled: true,
            completedRows: completedRows,
            pageFiles: List.of(files),
          );
        } catch (e) {
          if (await File(path).exists()) {
            await File(path).delete();
          }
          return ExportResult(
            files,
            failed,
            directory.path,
            completedRows: completedRows,
            pageFiles: List.of(files),
            warning:
                'ZIP packaging failed. Individual output files are available: $e',
          );
        }
      }
      return ExportResult(
        files,
        failed,
        directory.path,
        cancelled: cancelled,
        completedRows: completedRows,
        pageFiles: List.of(files),
      );
    } finally {
      await worker.dispose();
      _worker = null;
      for (final image in images.values) {
        image.dispose();
      }
      for (final path in partials) {
        final file = File(path);
        if (await file.exists()) await file.delete();
      }
    }
  }
}

int mathVolume(int pages, int capacity) =>
    capacity > 1 ? (pages ~/ capacity).clamp(1, 150) * capacity : pages;

class ExportDimensions {
  /// Bound decoded page memory as well as the page count during PDF assembly.
  static int pdfPagesPerVolume(int width, int height) =>
      (128 * 1024 * 1024 ~/ (width * height * 4)).clamp(1, 150);

  static (double, double) inches(Project p, ExportSettings s) {
    if (s.customSize && s.customWidth > 0 && s.customHeight > 0) {
      return (
        CodeLayout.mm(s.customWidth, s.unit, s.dpi) / 25.4,
        CodeLayout.mm(s.customHeight, s.unit, s.dpi) / 25.4,
      );
    }
    if (p.isCodeGeneration) {
      return (p.codeLayout.widthMm / 25.4, p.codeLayout.heightMm / 25.4);
    }
    return switch (s.paper) {
      'A4 landscape' => (11.6929, 8.2677),
      'A4 portrait' => (8.2677, 11.6929),
      'Letter' => (8.5, 11.0),
      _ => (
        p.images.isEmpty
            ? 8.0
            : p.images.first.width * p.images.first.crop[2] / 150,
        p.images.isEmpty
            ? 8.0 / p.ratio
            : p.images.first.height * p.images.first.crop[3] / 150,
      ),
    };
  }

  static (int, int) pixels(Project p, ExportSettings s) {
    final physical = inches(p, s);
    var width = physical.$1 * s.dpi, height = physical.$2 * s.dpi;
    if (s.longEdge > 0) {
      final scale = s.longEdge / (width > height ? width : height);
      width *= scale;
      height *= scale;
    }
    return (width.round(), height.round());
  }
}
