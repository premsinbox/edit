import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:bulk_certificate_editor/domain/entities/project.dart';
import 'package:bulk_certificate_editor/data/services/code_service.dart';
import 'package:bulk_certificate_editor/data/services/export_service.dart';
import 'code_addon_test.dart' show codeProject;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
  });
  test(
    'legacy sheet sizes stay fixed while 3 by 3 and 3 by 4 fit inside the sheet',
    () {
      final legacy = CodeLayout.fromJson({
        'layout': 'sheet',
        'width': 40,
        'height': 40,
        'columns': 3,
        'rows': 3,
      });
      expect(legacy.fitToPage, isFalse);
      expect(legacy.cell(1).x, 52);
      for (final preset in ['3x3', '3x4']) {
        final layout = CodeLayout()..usePreset(preset);
        expect(layout.error, isNull);
        expect(layout.capacity, preset == '3x3' ? 9 : 12);
        final first = layout.cell(0), last = layout.cell(layout.capacity - 1);
        expect(first.x, greaterThanOrEqualTo(layout.margin));
        expect(
          last.x + last.width,
          lessThanOrEqualTo(layout.sheetWidth - layout.margin + .001),
        );
        expect(
          last.y + last.height,
          lessThanOrEqualTo(layout.sheetHeight - layout.margin + .001),
        );
        expect(last.width / last.height, closeTo(1, .001));
        expect(CodeLayout.fromJson(layout.toJson()).fitToPage, isTrue);
      }
    },
  );
  test(
    'fitting retains barcode proportions and rejects impossible spacing',
    () {
      final layout = CodeLayout(width: 60, height: 30)..usePreset('3x4');
      expect(layout.cell(0).width / layout.cell(0).height, closeTo(2, .001));
      layout.margin = 200;
      expect(layout.error, isNotNull);
      layout.margin = 10;
      layout.columns = 0;
      expect(layout.error, isNotNull);
    },
  );
  test('duplicate errors refer to the spreadsheet row after disabled rows', () {
    final project = codeProject(count: 3);
    project.rows.first.enabled = false;
    project.rows.last.cells['Code'] = project.rows[1].cells['Code']!;
    expect(
      CodeService.validate(project).values.single.single,
      contains('also row 2'),
    );
  });
  for (final format in ['pdf', 'pdf-single']) {
    test(
      '$format exports actual grid pages and retains completed row IDs',
      () async {
        final dir = await Directory.systemTemp.createTemp('bulk-grid-export-');
        try {
          final project = codeProject(count: 20);
          project.codeLayout.usePreset('3x3');
          final result = await ExportService().run(
            project,
            project.activeRows,
            ExportSettings()
              ..format = format
              ..zip = false,
            dir,
            (_, _) {},
          );
          expect(result.failed, isEmpty);
          expect(result.completedRows, hasLength(20));
          if (format == 'pdf') {
            expect(result.files, hasLength(1));
            expect(
              latin1.decode(await File(result.files.single).readAsBytes()),
              matches(RegExp(r'/Count\s+3\b')),
            );
          } else {
            expect(result.files, hasLength(3));
            for (final file in result.files) {
              expect(
                latin1.decode(await File(file).readAsBytes()),
                matches(RegExp(r'/Count\s+1\b')),
              );
            }
          }
          final capture = Platform.environment['BULK_PRINT_OUTPUTS'];
          if (capture != null) {
            await Directory(capture).create(recursive: true);
            for (var i = 0; i < result.files.length; i++) {
              await File(
                result.files[i],
              ).copy('$capture/3x3-$format-${i + 1}.pdf');
            }
          }
        } finally {
          await dir.delete(recursive: true);
        }
      },
    );
  }
  test(
    'a failed grid row leaves its position blank and later rows keep their page',
    () async {
      final dir = await Directory.systemTemp.createTemp('bulk-grid-error-');
      try {
        final project = codeProject(count: 10);
        project.codeLayout.usePreset('3x3');
        project.rows[1].cells['Code'] = '';
        final result = await ExportService().run(
          project,
          project.activeRows,
          ExportSettings()
            ..format = 'pdf-single'
            ..zip = false,
          dir,
          (_, _) {},
        );
        expect(result.failed.keys, ['r1']);
        expect(result.completedRows, hasLength(9));
        expect(result.files, hasLength(2));
        final capture = Platform.environment['BULK_PRINT_OUTPUTS'];
        if (capture != null) {
          for (var i = 0; i < result.files.length; i++) {
            await File(
              result.files[i],
            ).copy('$capture/blank-slot-${i + 1}.pdf');
          }
        }
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
  test(
    'fitted PDF artwork is rendered at the chosen physical print resolution',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'bulk-grid-resolution-',
      );
      try {
        final project = codeProject(count: 1);
        project.codeLayout.width = 7;
        project.codeLayout.height = 7;
        project.codeLayout.usePreset('3x3');
        project.layers.add(
          LayerModel(
            id: 'caption',
            text: 'Fitted label',
            x: 0,
            y: .95,
            w: 1,
            h: .05,
            size: 24,
          ),
        );
        final result = await ExportService().run(
          project,
          project.activeRows,
          ExportSettings()
            ..format = 'pdf'
            ..dpi = 300
            ..zip = false,
          dir,
          (_, _) {},
        );
        expect(result.failed, isEmpty);
        final pdf = latin1.decode(
          await File(result.files.single).readAsBytes(),
        );
        final expectedWidth =
            (project.codeLayout.cell(0).width * 300 / 25.4).round();
        expect(RegExp('/Width\\s+$expectedWidth\\b').hasMatch(pdf), isTrue);
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
  test(
    'PDF scan check uses fitted print dimensions rather than intrinsic label dimensions',
    () async {
      final dir = await Directory.systemTemp.createTemp('bulk-grid-scan-');
      try {
        final project = codeProject(count: 1);
        project.rows.single.cells['Code'] =
            'https://example.org/${List.filled(80, 'a').join()}';
        project.codeLayout.width = 7;
        project.codeLayout.height = 7;
        project.codeLayout.usePreset('3x3');
        final result = await ExportService().run(
          project,
          project.activeRows,
          ExportSettings()
            ..format = 'pdf'
            ..zip = false
            ..scanEach = true,
          dir,
          (_, _) {},
        );
        expect(result.failed, isEmpty);
        expect(result.completedRows, hasLength(1));
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
}
