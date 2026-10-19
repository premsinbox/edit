import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:bulk_certificate_editor/bloc/project/project_controller.dart';
import 'package:bulk_certificate_editor/data/models/background_image_model.dart';
import 'package:bulk_certificate_editor/data/models/certificate_element.dart';
import 'package:bulk_certificate_editor/data/models/certificate_project.dart';
import 'package:bulk_certificate_editor/data/models/export_options.dart';
import 'package:bulk_certificate_editor/data/models/imported_sheet.dart';
import 'package:bulk_certificate_editor/data/parsers/tabular_parser.dart';
import 'package:bulk_certificate_editor/data/repositories/project_repository.dart';
import 'package:bulk_certificate_editor/render/certificate_painter.dart';
import 'package:bulk_certificate_editor/render/export_engine.dart';
import 'package:bulk_certificate_editor/render/text_template_engine.dart';

class MemoryRepository extends ProjectRepository {
  @override
  Future<void> saveProject(CertificateProject project) async {}
  @override
  Future<void> snapshot(CertificateProject project, String label) async {}
}

ImportedWorkbook twentyRows() => ImportedWorkbook(
  sheets: [
    ImportedSheet(
      name: 'People',
      rows: [
        ['Name', 'Role'],
        for (var i = 1; i <= 20; i++) ['Person $i', 'Member'],
      ],
    ),
  ],
);

ProjectController createController() {
  final controller = ProjectController(
    repository: MemoryRepository(),
    initialProject: CertificateProject.empty(),
  );
  controller.onInit();
  addTearDown(controller.onClose);
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('CSV preserves quoted newlines, Unicode and ignores blank rows', () async {
    final book = await TabularParser.parseBytes(
      bytes: Uint8List.fromList(
        utf8.encode(
          '\uFEFFName,Note\r\nதமிழ்,"Hello, world"\r\nAnil,"line one\nline two"\r\n,\r\n',
        ),
      ),
      fileName: 'people.csv',
    );
    final records = book.sheets.single.recordsAt(0);
    expect(records.length, 2);
    expect(records.first['Name'], 'தமிழ்');
    expect(records.first['Note'], 'Hello, world');
    expect(records.last['Note'], 'line one\nline two');
  });

  test('duplicate, blank and missing headers preserve every column', () {
    const sheet = ImportedSheet(
      name: 'Data',
      rows: [
        ['Name', 'Name', '', 'Name (2)'],
        ['A', 'B', 'C', 'D', 'E'],
      ],
    );
    expect(sheet.headersAt(0), [
      'Name',
      'Name (2)',
      'Column 3',
      'Name (2) (2)',
      'Column 5',
    ]);
    expect(sheet.recordsAt(0).single.values, ['A', 'B', 'C', 'D', 'E']);
    expect(sheet.recordsAt(50), isEmpty);
  });

  test('semicolon CSV and TSV are supported', () async {
    for (final entry in {'data.csv': ';', 'data.tsv': '\t'}.entries) {
      final book = await TabularParser.parseBytes(
        bytes: Uint8List.fromList(
          utf8.encode('Name${entry.value}Team\nA${entry.value}B'),
        ),
        fileName: entry.key,
      );
      expect(book.sheets.single.recordsAt(0).single, {
        'Name': 'A',
        'Team': 'B',
      });
    }
  });

  test('XLSX resolves absolute relationship targets and sparse cells', () async {
    final archive = Archive();
    void add(String path, String xml) {
      final bytes = utf8.encode(xml);
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
    }

    add(
      'xl/workbook.xml',
      '<workbook xmlns:r="r"><sheets><sheet name="People" r:id="r1"/></sheets></workbook>',
    );
    add(
      'xl/_rels/workbook.xml.rels',
      '<Relationships><Relationship Id="r1" Target="/xl/worksheets/custom.xml"/></Relationships>',
    );
    add(
      'xl/sharedStrings.xml',
      '<sst><si><t>Name</t></si><si><t>Alice</t></si></sst>',
    );
    add(
      'xl/worksheets/custom.xml',
      '<worksheet><sheetData><row><c r="A1" t="s"><v>0</v></c><c r="C1" t="inlineStr"><is><t>Team</t></is></c></row><row><c r="A2" t="s"><v>1</v></c><c r="C2" t="inlineStr"><is><t>Design</t></is></c></row></sheetData></worksheet>',
    );
    final book = await TabularParser.parseBytes(
      bytes: Uint8List.fromList(ZipEncoder().encode(archive)!),
      fileName: 'data.xlsx',
    );
    expect(book.sheets.single.recordsAt(0).single, {
      'Name': 'Alice',
      'Column 2': '',
      'Team': 'Design',
    });
  });

  test(
    'headers take precedence over built-in variables and blank values stay blank',
    () {
      final value = TextTemplateEngine.resolve(
        template: '{Name} {day} {Name|upper} {Blank}',
        row: {'Name': 'Ada', 'day': 'Monday', 'Blank': ''},
        index: 0,
      );
      expect(value.text, 'Ada Monday ADA ');
      expect(value.missingColumns, ['Blank']);
    },
  );

  test('20 rows produce 20 pages and navigation keeps master scope', () {
    final controller = createController();
    controller.workbook.value = twentyRows();
    expect(controller.commitWorkbook(), isTrue);
    expect(controller.activeRows.length, 20);
    controller.addText('{Name}');
    final rect = controller.selectedElement!.rect;
    for (var i = 0; i < 20; i++) {
      controller.selectPage(i);
      expect(controller.scope.value, EditScope.allPages);
      final element =
          CertificatePainter.elementsForPage(controller.value, i).single;
      expect(element.rect, rect);
      expect(
        TextTemplateEngine.resolve(
          template: element.template,
          row: controller.activeRows[i].values,
          index: i,
        ).text,
        'Person ${i + 1}',
      );
    }
  });

  test(
    'combining worksheets merges headers, replacing data resets overrides',
    () {
      final controller = createController();
      controller.importAllSheets.value = true;
      controller.workbook.value = const ImportedWorkbook(
        sheets: [
          ImportedSheet(
            name: 'A.csv',
            rows: [
              ['Name'],
              ['Ada'],
            ],
          ),
          ImportedSheet(
            name: 'B.xlsx',
            rows: [
              ['Name', 'Role'],
              ['Ben', 'Designer'],
            ],
          ),
        ],
      );
      expect(controller.commitWorkbook(), isTrue);
      expect(controller.headers, ['Name', 'Role']);
      expect(controller.activeRows.first.values['Role'], '');
      expect(controller.activeRows.last.values['Role'], 'Designer');
    },
  );

  test('page edits, apply-to-all, deletion, undo and redo respect scope', () {
    final controller = createController();
    controller.workbook.value = twentyRows();
    controller.commitWorkbook();
    controller.addText('{Name}');
    final id = controller.selectedElementId.value;
    controller.selectPage(2);
    controller.scope.value = EditScope.thisPageOnly;
    controller.selectElement(id);
    controller.updateSelected((element) => element.copyWith(fontSize: 70));
    controller.selectPage(3);
    controller.selectElement(id);
    controller.updateSelected((element) => element.copyWith(fontSize: 80));
    controller.promoteSelectedToMaster();
    for (var i = 0; i < 20; i++) {
      expect(
        CertificatePainter.elementsForPage(controller.value, i).single.fontSize,
        80,
      );
    }
    controller.scope.value = EditScope.thisPageOnly;
    controller.deleteSelected();
    expect(
      CertificatePainter.elementsForPage(controller.value, 3).single.hidden,
      isTrue,
    );
    expect(
      CertificatePainter.elementsForPage(controller.value, 2).single.hidden,
      isFalse,
    );
    controller.undo();
    expect(
      CertificatePainter.elementsForPage(controller.value, 3).single.hidden,
      isFalse,
    );
    controller.redo();
    expect(
      CertificatePainter.elementsForPage(controller.value, 3).single.hidden,
      isTrue,
    );
  });

  test('skipping a row keeps another row’s page edits with that row', () {
    final controller = createController();
    controller.workbook.value = twentyRows();
    controller.commitWorkbook();
    controller.selectPage(2);
    controller.scope.value = EditScope.thisPageOnly;
    controller.addText('Only Person 3');
    controller.toggleSkipRow(0, true);
    expect(controller.activeRows[1].values['Name'], 'Person 3');
    expect(
      CertificatePainter.elementsForPage(controller.value, 1).single.template,
      'Only Person 3',
    );
    expect(CertificatePainter.elementsForPage(controller.value, 2), isEmpty);
  });

  test(
    'exports 20 PNGs with shared artwork in the same position and a complete ZIP',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'bulk-image-test',
      );
      addTearDown(() => directory.delete(recursive: true));
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => directory.path);
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(
        const Rect.fromLTWH(0, 0, 10, 10),
        Paint()..color = const Color(0xFFFF0000),
      );
      final picture = recorder.endRecording();
      final logo = await picture.toImage(10, 10);
      addTearDown(logo.dispose);
      addTearDown(picture.dispose);
      final controller = createController();
      controller.workbook.value = twentyRows();
      controller.commitWorkbook();
      final project = controller.value.copyWith(
        pageSize: const Size(160, 100),
        backgrounds: const [BackgroundImageModel(id: 'master', name: 'Master')],
        masterElements: const [
          CertificateElement(
            id: 'name',
            type: CertificateElementType.text,
            template: '{Name}',
            rect: Rect.fromLTWH(.1, .5, .8, .3),
            fontSize: 14,
          ),
          CertificateElement(
            id: 'logo',
            type: CertificateElementType.image,
            template: 'Logo',
            assetPath: 'logo.png',
            rect: Rect.fromLTWH(.1, .1, .2, .2),
          ),
        ],
      );
      final result = await ExportEngine(
        project: project,
        images: {'logo.png': logo},
      ).export(
        options: const ExportOptions(dpi: 150, zipBundle: true),
        pageIndexes: List.generate(20, (i) => i),
        onProgress: (_) {},
      );
      expect(result.failures, isEmpty);
      final pngs =
          result.createdFiles
              .where((file) => file.path.endsWith('.png'))
              .toList();
      expect(pngs.length, 20);
      expect(pngs.map((file) => file.path).toSet().length, 20);
      for (final file in pngs) {
        final image = img.decodePng(await file.readAsBytes())!;
        expect(image.width, 160);
        expect(image.height, 100);
        final pixel = image.getPixel(32, 20);
        expect(pixel.r, 255);
        expect(pixel.g, 0);
        expect(pixel.b, 0);
      }
      final zip = ZipDecoder().decodeBytes(
        await result.createdFiles.last.readAsBytes(),
      );
      expect(zip.files.where((file) => file.name.endsWith('.png')).length, 20);
    },
  );
}
