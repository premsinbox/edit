import 'dart:convert';
import 'dart:isolate';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:bulk_certificate_editor/data/services/export_service.dart';
import 'package:bulk_certificate_editor/data/services/export_worker.dart';
import 'package:bulk_certificate_editor/data/services/certificate_renderer.dart';
import 'package:bulk_certificate_editor/domain/entities/project.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late Project project;

  setUpAll(() async {
    await (FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
  });

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('bulk-image-export-');
    final source = img.Image(width: 240, height: 160);
    img.fill(source, color: img.ColorRgb8(240, 244, 238));
    final background = File('${directory.path}/background.png');
    await background.writeAsBytes(img.encodePng(source));
    project =
        Project(id: 'project', name: 'Awards')
          ..ratio = 1.5
          ..images = [
            BackgroundAsset(
              id: 'background',
              path: background.path,
              width: 240,
              height: 160,
            ),
          ]
          ..headers = ['Name', 'Code']
          ..rows = [
            Recipient(id: 'ada', cells: {'Name': 'A/B', 'Code': 'ALPHA'}),
            Recipient(id: 'grace', cells: {'Name': 'A:B', 'Code': 'BETA'}),
          ]
          ..layers = [
            LayerModel(
              id: 'name',
              text: '{Code}',
              x: .05,
              y: .1,
              w: .9,
              h: .25,
              size: 96,
            ),
            LayerModel(
              id: 'qr',
              type: 'qr',
              text: 'https://example.org/{Code}',
              x: .68,
              y: .55,
              w: .22,
              h: .33,
            ),
          ];
  });

  tearDown(() async {
    await directory.delete(recursive: true);
  });

  test(
    'PNG ZIP contains distinct personalized images with safe unique names',
    () async {
      final progress = <(int, int)>[];
      final result = await ExportService().run(
        project,
        project.activeRows,
        ExportSettings()..filename = '{Name}',
        directory,
        (done, total) => progress.add((done, total)),
      );
      expect(result.failed, isEmpty);
      expect(result.cancelled, isFalse);
      expect(progress, [(1, 2), (2, 2)]);
      expect(result.files.single, endsWith('/Awards.zip'));
      final zip = ZipDecoder().decodeBytes(
        await File(result.files.single).readAsBytes(),
      );
      expect(zip.files.map((file) => file.name), ['A_B.png', 'A_B_2.png']);
      final first = img.decodePng(zip.files.first.content)!;
      expect((first.width, first.height), (240, 160));
      final corner = first.getPixel(0, 0);
      expect([corner.r, corner.g, corner.b], [240, 244, 238]);
      final qrPixels = first.getRange(163, 88, 53, 53);
      var darkQrPixels = 0;
      while (qrPixels.moveNext()) {
        final pixel = qrPixels.current;
        if (pixel.r < 100 && pixel.g < 100 && pixel.b < 100) {
          darkQrPixels++;
        }
      }
      expect(darkQrPixels, greaterThan(100));
      expect(
        zip.files.first.content,
        isNot(orderedEquals(zip.files.last.content)),
      );
    },
  );

  test(
    'JPEG output decodes at the requested original canvas dimensions',
    () async {
      final result = await ExportService().run(
        project,
        [project.rows.first],
        ExportSettings()
          ..format = 'jpg'
          ..zip = false,
        directory,
        (_, _) {},
      );
      expect(result.failed, isEmpty);
      final bytes = await File(result.files.single).readAsBytes();
      expect(bytes.take(2), [0xff, 0xd8]);
      final decoded = img.decodeJpg(bytes)!;
      expect((decoded.width, decoded.height), (240, 160));
    },
  );

  test(
    'combined PDF splits 151 tiny certificates into volumes of 150 and 1',
    () async {
      project
        ..ratio = 2
        ..layers.clear()
        ..rows = List.generate(
          151,
          (index) => Recipient(id: 'row-$index', cells: {'Name': '$index'}),
        );
      project.images.single
        ..width = 20
        ..height = 10;
      final result = await ExportService().run(
        project,
        project.activeRows,
        ExportSettings()
          ..format = 'pdf'
          ..filename = '{#}'
          ..zip = false,
        directory,
        (_, _) {},
      );
      expect(result.failed, isEmpty);
      expect(result.files, hasLength(2));
      expect(result.files.first, endsWith('/Awards_volume_1.pdf'));
      expect(result.files.last, endsWith('/Awards_volume_2.pdf'));
      for (var index = 0; index < 2; index++) {
        final bytes = await File(result.files[index]).readAsBytes();
        expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
        final source = latin1.decode(bytes);
        expect(
          RegExp(r'/Type\s*/Page(?!s)\b').allMatches(source).length,
          index == 0 ? 150 : 1,
        );
      }
      expect(
        Directory(result.directory).listSync().whereType<File>().every(
          (file) => file.path.endsWith('.pdf'),
        ),
        isTrue,
        reason: 'Temporary page rasters should be removed after PDF assembly.',
      );
    },
  );

  test(
    'a missing image reports the recipient failure without a partial file',
    () async {
      project.images.single.path = '${directory.path}/missing.png';
      final result = await ExportService().run(
        project,
        [project.rows.first],
        ExportSettings()..zip = false,
        directory,
        (_, _) {},
      );
      expect(result.files, isEmpty);
      expect(result.failed.keys, ['ada']);
      expect(result.failed['ada'], contains('missing or unreadable'));
      expect(Directory(result.directory).listSync(), isEmpty);
    },
  );
  test('PDF volume limits account for resolution as well as page count', () {
    expect(ExportDimensions.pdfPagesPerVolume(20, 10), 150);
    expect(ExportDimensions.pdfPagesPerVolume(3840, 2560), 3);
    expect(ExportDimensions.pdfPagesPerVolume(4961, 7016), 1);
  });

  test(
    'shared export assets are reused across pages without re-decoding',
    () async {
      final result = await ExportService().run(
        project,
        project.activeRows,
        ExportSettings()..zip = false,
        directory,
        (done, _) {
          if (done == 1) File(project.images.single.path).deleteSync();
        },
      );
      expect(result.failed, isEmpty);
      expect(result.files, hasLength(2));
      expect(result.files.every((p) => File(p).existsSync()), isTrue);
    },
  );

  for (final stage in [
    'Encoding page',
    'Building PDF volume',
    'Packaging ZIP',
  ]) {
    test(
      'cancel during $stage removes partials and preserves finished files',
      () async {
        final service = ExportService();
        final result = await service.run(
          project,
          project.activeRows,
          ExportSettings()..format = stage.contains('PDF') ? 'pdf' : 'png',
          directory,
          (_, __) {},
          onStage: (value) {
            if (value.startsWith(stage)) service.cancelled = true;
          },
        );
        expect(result.cancelled, isTrue);
        expect(result.failed, isEmpty);
        final actual =
            Directory(
              result.directory,
            ).listSync().whereType<File>().map((f) => f.path).toSet();
        expect(actual, result.files.toSet());
        expect(result.files.length, stage == 'Packaging ZIP' ? 2 : 0);
        // A cancelled service can start again with a fresh worker.
        final retry = await service.run(
          project,
          [project.rows.first],
          ExportSettings()..zip = false,
          directory,
          (_, __) {},
        );
        expect(retry.cancelled, isFalse);
        expect(retry.files, hasLength(1));
      },
    );
  }

  test('worker survives task failure and cancels during startup', () async {
    final worker = ExportWorker();
    try {
      await expectLater(worker.run('unknown', {}), throwsStateError);
      await worker.run('zip', {
        'paths': <String>[],
        'path': '${directory.path}/empty.zip',
      });
      expect(File('${directory.path}/empty.zip').existsSync(), isTrue);
    } finally {
      await worker.dispose();
    }
    final starting = ExportWorker();
    final job = starting.run('zip', {
      'paths': <String>[],
      'path': '${directory.path}/cancel.zip',
    });
    final assertion = expectLater(job, throwsA(isA<ExportCancelled>()));
    starting.close();
    await assertion;
    await starting.dispose();
    expect(File('${directory.path}/cancel.zip').existsSync(), isFalse);
  });

  test(
    'UI event loop remains available while an encoding worker is cancelled',
    () async {
      final worker = ExportWorker();
      try {
        await worker.run('zip', {
          'paths': <String>[],
          'path': '${directory.path}/warmup.zip',
        });
        final job = worker.run('raster', {
          'width': 4096,
          'height': 4096,
          'rgba': TransferableTypedData.fromList([Uint8List(4096 * 4096 * 4)]),
          'path': '${directory.path}/large.png',
          'jpg': false,
          'quality': 95,
        });
        final assertion = expectLater(job, throwsA(isA<ExportCancelled>()));
        // The main event loop must process this timer while encoding is pending.
        await Future<void>.delayed(const Duration(milliseconds: 1));
        worker.close();
        await assertion;
      } finally {
        await worker.dispose();
      }
    },
  );

  test(
    'portrait decoding bounds the longest edge and retains aspect ratio',
    () async {
      final tall = img.Image(width: 80, height: 640);
      final path = '${directory.path}/tall.png';
      await File(path).writeAsBytes(img.encodePng(tall));
      final decoded = await ImageCacheService.decode(path, 160);
      try {
        expect((decoded.width, decoded.height), (20, 160));
      } finally {
        decoded.dispose();
      }
    },
  );

  test(
    'cancelled retry retains unresolved failures until their output completes',
    () {
      final previous = ExportResult(
        ['old.png'],
        {'ada': 'missing', 'grace': 'missing'},
        '/old',
      );
      final current = ExportResult(
        ['ada.png'],
        {},
        '/new',
        cancelled: true,
        completedRows: {'ada'},
      );
      final merged = ExportResult.mergeRetry(previous, current);
      expect(merged.files, ['old.png', 'ada.png']);
      expect(merged.failed, {'grace': 'missing'});
      expect(merged.cancelled, isTrue);
    },
  );

  test(
    'unsupported formats and stale or empty pages cannot report success',
    () async {
      final service = ExportService();
      await expectLater(
        service.run(
          project,
          project.activeRows,
          ExportSettings()..format = 'webp',
          directory,
          (_, __) {},
        ),
        throwsFormatException,
      );
      await expectLater(
        service.run(project, [], ExportSettings(), directory, (_, __) {}),
        throwsFormatException,
      );
      await expectLater(
        service.run(
          project,
          [Recipient(id: 'missing', cells: {})],
          ExportSettings(),
          directory,
          (_, __) {},
        ),
        throwsFormatException,
      );
    },
  );
  test('duplicate selections use document order and each page once', () async {
    final result = await ExportService().run(
      project,
      [project.rows.last, project.rows.first, project.rows.last],
      ExportSettings()..zip = false,
      directory,
      (_, __) {},
    );
    expect(result.failed, isEmpty);
    expect(result.files, hasLength(2));
    expect(result.files.first, endsWith('Image 1.png'));
    expect(result.files.last, endsWith('Image 2.png'));
  });
  for (final format in ['png', 'jpg', 'pdf', 'pdf-single']) {
    test('selected recipient exports alone as $format', () async {
      final result = await ExportService().run(
        project,
        [project.rows.last],
        ExportSettings()
          ..format = format
          ..zip = false,
        directory,
        (_, __) {},
      );
      expect(result.failed, isEmpty);
      expect(result.files, hasLength(1));
      final bytes = await File(result.files.single).readAsBytes();
      if (format.startsWith('pdf')) {
        expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
        expect(
          RegExp(r'/Type\s*/Page(?!s)\b').allMatches(latin1.decode(bytes)),
          hasLength(1),
        );
      } else {
        expect(img.decodeImage(bytes), isNotNull);
        expect(result.files.single, endsWith('Image 2.$format'));
      }
    });
  }
  test(
    'empty bound QR values fail the affected recipient instead of creating blank codes',
    () async {
      project.layers.last.text = '{Missing}';
      final result = await ExportService().run(
        project,
        [project.rows.last],
        ExportSettings()..zip = false,
        directory,
        (_, __) {},
      );
      expect(result.files, isEmpty);
      expect(result.failed.keys, ['grace']);
      project.layers.last.text = '{Code}';
      project.rows.last.cells['Code'] = ' ';
      final empty = await ExportService().run(
        project,
        [project.rows.last],
        ExportSettings()..zip = false,
        directory,
        (_, __) {},
      );
      expect(empty.files, isEmpty);
      expect(empty.failed['grace'], contains('QR content is empty'));
    },
  );

  test(
    '4K output renders the saved watermark and spreadsheet-based names',
    () async {
      project
        ..sourceName = 'Recipients.xlsx'
        ..layers = [
          LayerModel(
            id: 'mark',
            type: 'watermark',
            text: 'SAMPLE',
            x: 0,
            y: 0,
            w: 1,
            h: 1,
            size: 180,
            opacity: .7,
            pattern: 'single',
          ),
        ];
      final result = await ExportService().run(
        project,
        [project.rows.last],
        ExportSettings()
          ..zip = false
          ..longEdge = 3840,
        directory,
        (_, __) {},
      );
      expect(result.failed, isEmpty);
      expect(result.files.single, endsWith('/Recipients 2.png'));
      final image =
          img.decodePng(await File(result.files.single).readAsBytes())!;
      expect((image.width, image.height), (3840, 2560));
      expect(
        image.any((pixel) => pixel.r < 180 && pixel.g < 180 && pixel.b < 180),
        isTrue,
      );
      expect(
        Project.fromJson(project.toJson()).layers.single.pattern,
        'single',
      );
    },
  );
}
