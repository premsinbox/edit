import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:bulk_certificate_editor/data/services/export_service.dart';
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
}
