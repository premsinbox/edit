import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:bulk_certificate_editor/data/services/print_service.dart';
import 'package:bulk_certificate_editor/data/services/export_share_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bulk_certificate_editor/domain/entities/project.dart';
import 'package:bulk_certificate_editor/data/services/code_service.dart';
import 'package:bulk_certificate_editor/data/services/code_scan.dart';
import 'package:bulk_certificate_editor/data/services/export_service.dart';
import 'package:bulk_certificate_editor/data/services/export_worker.dart';
import 'package:archive/archive.dart';

Project codeProject({String kind = 'qr', int count = 2}) {
  final matrix = kind == 'qr' || kind == 'data-matrix';
  return Project(id: 'codes', name: 'Codes')
    ..generationMode = kind == 'qr' ? 'qr' : 'barcode'
    ..codeLayout = CodeLayout(width: matrix ? 40 : 60, height: matrix ? 40 : 30)
    ..ratio = matrix ? 1 : 2
    ..headers = ['Code']
    ..rows = List.generate(
      count,
      (i) => Recipient(id: 'r$i', cells: {'Code': 'ITEM-${i + 1}'}),
    )
    ..layers = [
      LayerModel(
        id: 'code',
        type: kind == 'qr' ? 'qr' : 'barcode',
        text: '{Code}',
        x: 0,
        y: 0,
        w: 1,
        h: 1,
        color: 0xff000000,
        code: CodeOptions(
          enabled: true,
          kind: kind,
          margin: matrix ? 4 : 10,
          label: !matrix,
          rejectDuplicates: true,
        ),
      ),
    ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'legacy certificate QR content is not revalidated with new correction defaults',
    () {
      final p = codeProject()..generationMode = 'certificate';
      p.layers.single.code = CodeOptions();
      p.rows.first.cells['Code'] = List.filled(1800, 'a').join();
      expect(CodeService.validate(p), isEmpty);
    },
  );
  test('QR Unicode and a center logo decode with high correction', () async {
    final dir = await Directory.systemTemp.createTemp('bulk-code-logo-');
    try {
      final logo = img.Image(width: 64, height: 32);
      img.fill(logo, color: img.ColorRgb8(0, 128, 110));
      final file = await File(
        '${dir.path}/logo.png',
      ).writeAsBytes(img.encodePng(logo));
      final layer = codeProject().layers.single;
      layer.code.logoPath = file.path;
      layer.code.correction = 'L'; // Encoder enforces H when a logo is present.
      final check = await scanCode({
        'layer': layer.toJson(),
        'value': 'https://example.org/தமிழ்/✓',
        'width': 900,
        'height': 900,
      });
      expect(check['ok'], isTrue, reason: '$check');
    } finally {
      await dir.delete(recursive: true);
    }
  });
  test(
    'selected code pages export in source order and report invalid rows',
    () async {
      final dir = await Directory.systemTemp.createTemp('bulk-code-selected-');
      try {
        final p = codeProject(count: 4);
        p.rows[2].cells['Code'] = p.rows[0].cells['Code']!;
        final result = await ExportService().run(
          p,
          [p.rows[3], p.rows[2], p.rows[1]],
          ExportSettings()
            ..format = 'svg'
            ..zip = false,
          dir,
          (_, _) {},
        );
        expect(result.completedRows, {'r1', 'r3'});
        expect(result.failed.keys, ['r2']);
        expect(result.failed['r2'], contains('Duplicate'));
        final contents = await Future.wait(
          result.files.map((f) => File(f).readAsString()),
        );
        expect(contents, hasLength(2));
        expect(result.pageFiles, result.files);
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
  test(
    'cancelling a vector batch retains completed outputs and stops the worker',
    () async {
      final dir = await Directory.systemTemp.createTemp('bulk-code-cancel-');
      try {
        final p = codeProject(count: 1000), service = ExportService();
        final result = await service.run(
          p,
          p.activeRows,
          ExportSettings()
            ..format = 'svg'
            ..zip = false,
          dir,
          (n, t) {
            if (n == 5) service.cancelled = true;
          },
        );
        expect(result.cancelled, isTrue);
        expect(result.completedRows, hasLength(5));
        expect(result.files, hasLength(5));
        for (final f in result.files) {
          expect(await File(f).length(), greaterThan(0));
        }
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
  for (final format in ['png', 'svg']) {
    test(
      'a missing QR logo is reported for $format instead of omitted',
      () async {
        final dir = await Directory.systemTemp.createTemp(
          'bulk-code-missing-logo-',
        );
        try {
          final p = codeProject(count: 1);
          p.layers.single.code.logoPath = '${dir.path}/missing.png';
          final result = await ExportService().run(
            p,
            p.activeRows,
            ExportSettings()
              ..format = format
              ..zip = false,
            dir,
            (_, _) {},
          );
          expect(result.files, isEmpty);
          expect(result.failed.values.single, contains('QR logo is missing'));
        } finally {
          await dir.delete(recursive: true);
        }
      },
    );
  }
  test(
    'a certificate SVG retains vector code geometry between artwork segments',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'bulk-certificate-vector-',
      );
      try {
        final p = codeProject(count: 1)..generationMode = 'certificate';
        final image = img.Image(width: 120, height: 120);
        img.fill(image, color: img.ColorRgb8(240, 240, 240));
        final background = await File(
          '${dir.path}/background.png',
        ).writeAsBytes(img.encodePng(image));
        p.images = [
          BackgroundAsset(
            id: 'bg',
            path: background.path,
            width: 120,
            height: 120,
          ),
        ];
        p.layers.add(
          LayerModel(
            id: 'over',
            type: 'shape',
            text: 'rectangle',
            x: .9,
            y: .9,
            w: .1,
            h: .1,
          ),
        );
        final result = await ExportService().run(
          p,
          p.activeRows,
          ExportSettings()
            ..format = 'svg'
            ..zip = false
            ..dpi = 150,
          dir,
          (_, _) {},
        );
        expect(result.failed, isEmpty);
        final svg = await File(result.files.single).readAsString();
        expect(RegExp('data:image/png;base64,').allMatches(svg), hasLength(2));
        expect(
          svg.indexOf('shape-rendering="crispEdges"'),
          greaterThan(svg.indexOf('data:image/png;base64,')),
        );
        expect(
          svg.lastIndexOf('data:image/png;base64,'),
          greaterThan(svg.indexOf('shape-rendering="crispEdges"')),
        );
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
  test(
    'SVG sharing uses its MIME type and printing passes physical page dimensions',
    () async {
      expect(ExportShareService.mime('label.svg'), 'image/svg+xml');
      final dir = await Directory.systemTemp.createTemp('bulk-print-channel-');
      MethodCall? request;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(PrintService.channel, (call) async {
            request = call;
            return null;
          });
      try {
        final file = await File(
          '${dir.path}/labels.pdf',
        ).writeAsString('%PDF-1.7');
        await PrintService().printPdf(file.path, widthMm: 58, heightMm: 40);
        expect(request?.method, 'printPdf');
        expect(request?.arguments, {
          'path': file.path,
          'widthMm': 58.0,
          'heightMm': 40.0,
        });
      } finally {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(PrintService.channel, null);
        await dir.delete(recursive: true);
      }
    },
  );
  test(
    'PDF export embeds QR logos and scan-checks each actual-size code',
    () async {
      final dir = await Directory.systemTemp.createTemp('bulk-logo-pdf-');
      try {
        final logo = img.Image(width: 32, height: 32);
        img.fill(logo, color: img.ColorRgb8(0, 128, 105));
        final file = await File(
          '${dir.path}/logo.png',
        ).writeAsBytes(img.encodePng(logo));
        final p = codeProject();
        p.layers.single.code.logoPath = file.path;
        final result = await ExportService().run(
          p,
          p.activeRows,
          ExportSettings()
            ..format = 'pdf'
            ..zip = false
            ..scanEach = true,
          dir,
          (_, _) {},
        );
        expect(result.failed, isEmpty);
        expect(result.completedRows, hasLength(2));
        final pdf = latin1.decode(
          await File(result.files.single).readAsBytes(),
        );
        expect(pdf, startsWith('%PDF'));
        expect(RegExp(r'/Subtype\s*/Image\b').hasMatch(pdf), isTrue);
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
  test(
    'SVG physical headers and PNG DPI retain the requested print dimensions',
    () async {
      final dir = await Directory.systemTemp.createTemp('bulk-code-units-');
      try {
        final p = codeProject(count: 1);
        for (final format in ['svg', 'png']) {
          final result = await ExportService().run(
            p,
            p.activeRows,
            ExportSettings()
              ..format = format
              ..zip = false
              ..dpi = 300,
            dir,
            (_, _) {},
          );
          expect(result.failed, isEmpty);
          final bytes = await File(result.files.single).readAsBytes();
          if (format == 'svg') {
            final svg = utf8.decode(bytes);
            expect(svg, contains('width="40.000000mm"'));
            expect(svg, contains('height="40.000000mm"'));
            expect(svg, contains('viewBox="0 0 472.0 472.0"'));
          } else {
            final info = img.PngDecoder().startDecode(bytes) as img.PngInfo;
            expect(info.width, 472);
            expect(info.height, 472);
            expect(
              info.pixelDimensions,
              img.PngPhysicalPixelDimensions.dpi(300),
            );
          }
        }
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
  test(
    'older certificate JSON keeps certificate mode and QR compatibility',
    () {
      final old =
          Project(id: 'old', name: 'Old').toJson()
            ..remove('generationMode')
            ..remove('codeLayout')
            ..remove('generationHistory');
      final p = Project.fromJson(old);
      expect(p.generationMode, 'certificate');
      expect(p.isCodeGeneration, isFalse);
      final layer =
          LayerModel(id: 'old-qr', type: 'qr').toJson()..remove('code');
      final restored = LayerModel.fromJson(layer);
      expect(restored.code.enabled, isFalse);
      expect(restored.isArtwork, isFalse);
    },
  );
  test('EAN and UPC check digits and Code 39 character rules are explicit', () {
    expect(
      CodeService.normalize('590123412345', CodeOptions(kind: 'ean13')),
      '5901234123457',
    );
    expect(
      CodeService.normalize('03600029145', CodeOptions(kind: 'upca')),
      '036000291452',
    );
    expect(
      CodeService.error('5901234123450', CodeOptions(kind: 'ean13')),
      contains('check digit'),
    );
    expect(CodeService.error('hello', CodeOptions(kind: 'code39')), isNotNull);
    expect(CodeService.error('HELLO-001', CodeOptions(kind: 'code39')), isNull);
    expect(
      CodeService.error('தமிழ்', CodeOptions(kind: 'code128')),
      contains('QR'),
    );
  });
  test(
    'paste and sequence preserve leading zeroes and large numeric starts',
    () {
      final paste = makeCodeRows({'mode': 'paste', 'text': '001\n002\n\n003'});
      expect((paste['rows'] as List).map((v) => v['cells']['Code']), [
        '001',
        '002',
        '003',
      ]);
      final seq = makeCodeRows({
        'mode': 'sequence',
        'start': '999999999999999999999',
        'count': 3,
        'padding': 0,
        'prefix': 'ID-',
      });
      expect(seq['rows'][2]['cells']['Code'], 'ID-1000000000000000000001');
      expect(
        () => makeCodeRows({
          'mode': 'sequence',
          'start': '-1',
          'count': 1000,
          'padding': 0,
          'prefix': '',
        }),
        throwsFormatException,
      );
    },
  );
  test(
    'validation uses per-page overrides and reports duplicate and invalid rows',
    () {
      final p = codeProject()..rows[1].cells['Code'] = 'ITEM-1';
      expect(CodeService.validate(p)['r1']!.join(' '), contains('Duplicate'));
      p.overrides['r0'] = {
        'code': {'text': '{Missing}'},
      };
      expect(
        CodeService.validate(p)['r0']!.join(' '),
        contains('Missing column'),
      );
    },
  );
  for (final kind in CodeOptions.types.keys) {
    test('$kind rendered sample can be decoded at production size', () async {
      final value = switch (kind) {
        'ean13' => '5901234123457',
        'upca' => '036000291452',
        _ => 'ITEM-001',
      };
      final p = codeProject(kind: kind), layer = p.layers.single;
      final check = await scanCode({
        'layer': layer.toJson(),
        'value': value,
        'width': 900,
        'height': layer.code.matrix ? 900 : 450,
      });
      expect(check['ok'], isTrue, reason: '$kind: $check');
      expect(check['decoded'], value);
    });
  }
  test(
    'physical units and sheet capacity validate without silently scaling labels',
    () {
      expect(CodeLayout.mm(1, 'inch', 300), 25.4);
      expect(CodeLayout.mm(300, 'px', 300), 25.4);
      final l = CodeLayout(
        width: 50,
        height: 30,
        layout: 'sheet',
        columns: 3,
        rows: 8,
        gapX: 2,
        gapY: 2,
        margin: 10,
      );
      expect(l.error, isNull);
      expect(l.capacity, 24);
      l.columns = 10;
      expect(l.error, contains('do not fit'));
    },
  );
  test('code models serialize and SVG escapes user label content', () {
    final p = codeProject();
    p.layers.first.code.label = true;
    p.layers.first.code.labelText = '<script>&"';
    final restored = Project.fromJson(jsonDecode(jsonEncode(p.toJson())));
    expect(restored.toJson(), p.toJson());
    final svg = CodeService.fragment(
      'ITEM-1',
      restored.layers.first.code,
      400,
      400,
      0xff000000,
      label: restored.layers.first.code.labelText,
    );
    expect(svg, contains('&lt;script&gt;'));
    expect(svg, contains('<rect'));
    expect(svg, isNot(contains('<script>')));
  });
  test(
    'one thousand codes export through the existing worker into a named SVG ZIP',
    () async {
      final dir = await Directory.systemTemp.createTemp('bulk-code-addon-');
      try {
        final p = codeProject(count: 1000)..sourceName = 'Inventory.csv';
        final settings =
            ExportSettings()
              ..format = 'svg'
              ..zip = true
              ..dpi = 150;
        var progress = 0;
        final result = await ExportService().run(
          p,
          p.activeRows,
          settings,
          dir,
          (n, t) => progress = n,
        );
        expect(result.failed, isEmpty);
        expect(result.completedRows, hasLength(1000));
        expect(progress, 1000);
        expect(result.files.single, endsWith('/Inventory.zip'));
        final zip = ZipDecoder().decodeBytes(
          await File(result.files.single).readAsBytes(),
        );
        expect(zip.files, hasLength(1000));
        expect(zip.files.first.name, endsWith('.svg'));
        expect(utf8.decode(zip.files.first.content), contains('<rect'));
      } finally {
        await dir.delete(recursive: true);
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
  test(
    'combined code PDF stays vector and fills multiple label sheets',
    () async {
      final dir = await Directory.systemTemp.createTemp('bulk-code-pdf-');
      try {
        final p = codeProject(count: 7);
        p.codeLayout = CodeLayout(
          width: 40,
          height: 40,
          layout: 'sheet',
          columns: 2,
          rows: 3,
          sheetWidth: 100,
          sheetHeight: 150,
          gapX: 2,
          gapY: 2,
          margin: 5,
        );
        final result = await ExportService().run(
          p,
          p.activeRows,
          ExportSettings()
            ..format = 'pdf'
            ..zip = false,
          dir,
          (_, __) {},
        );
        expect(result.failed, isEmpty);
        expect(result.files, hasLength(1));
        final text = latin1.decode(
          await File(result.files.single).readAsBytes(),
        );
        expect(text, startsWith('%PDF'));
        expect(text, contains('/Count 2'));
        expect(text, isNot(contains('/Subtype /Image')));
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
  test('worker scan request returns a result and remains reusable', () async {
    final worker = ExportWorker();
    try {
      final layer = codeProject().layers.single;
      final bad =
          await worker.request('scan', {
                'layer': layer.toJson(),
                'value': 'ITEM-1',
                'width': 10,
                'height': 10,
              })
              as Map;
      expect(bad['ok'], isFalse);
      final good =
          await worker.request('scan', {
                'layer': layer.toJson(),
                'value': 'ITEM-1',
                'width': 600,
                'height': 600,
              })
              as Map;
      expect(good['ok'], isTrue);
    } finally {
      await worker.dispose();
    }
  });
}
