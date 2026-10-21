import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart' as excel;
import 'package:xml/xml.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:bulk_certificate_editor/data/database/app_database.dart';
import 'package:bulk_certificate_editor/data/repositories/project_repository.dart';
import 'package:bulk_certificate_editor/data/services/certificate_renderer.dart';
import 'package:bulk_certificate_editor/data/services/spreadsheet_service.dart';
import 'package:bulk_certificate_editor/domain/entities/project.dart';
import 'package:bulk_certificate_editor/features/editor/project_flow_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'cached XLSX formulas import values and uncached formulas become blank',
    () {
      final book = excel.Excel.createExcel();
      final sheet = book['Sheet1'];
      sheet
          .cell(excel.CellIndex.indexByString('A1'))
          .value = excel.TextCellValue('Score');
      sheet
          .cell(excel.CellIndex.indexByString('B1'))
          .value = excel.TextCellValue('Uncached');
      sheet
          .cell(excel.CellIndex.indexByString('A2'))
          .value = excel.FormulaCellValue('2+2');
      sheet
          .cell(excel.CellIndex.indexByString('B2'))
          .value = excel.FormulaCellValue('3+3');
      final source = ZipDecoder().decodeBytes(book.encode()!);
      final modified = Archive();
      for (final file in source.files) {
        if (file.name == 'xl/worksheets/sheet1.xml') {
          final xml = XmlDocument.parse(utf8.decode(file.content));
          for (final cell in xml
              .findAllElements('c')
              .where((c) => c.getElement('f') != null)) {
            cell.children.removeWhere(
              (e) => e is XmlElement && e.name.local == 'v',
            );
            if (cell.getAttribute('r') == 'A2') {
              cell.children.add(XmlElement(XmlName('v'), [], [XmlText('4')]));
            }
          }
          final bytes = utf8.encode(xml.toXmlString());
          modified.addFile(ArchiveFile(file.name, bytes.length, bytes));
        } else {
          modified.addFile(file);
        }
      }
      final decoded = decodeSpreadsheet({
        'bytes': Uint8List.fromList(ZipEncoder().encode(modified)!),
        'ext': 'xlsx',
      });
      expect(decoded['Sheet1'], [
        ['Score', 'Uncached'],
        ['4', ''],
      ]);
    },
  );
  test('page order is isolated and survives serialization', () {
    final p = Project(id: 'p', name: 'Awards')
      ..layers = [LayerModel(id: 'first'), LayerModel(id: 'second')];
    p.overrides['ada'] = {
      '__order__': {
        'ids': ['second', 'first'],
      },
    };
    final restored = Project.fromJson(jsonDecode(jsonEncode(p.toJson())));
    expect(restored.layersFor('ada').map((l) => l.id), ['second', 'first']);
    expect(restored.layersFor('grace').map((l) => l.id), ['first', 'second']);
    expect(restored.layers.map((l) => l.id), ['first', 'second']);
  });
  test('matching uses exact original filenames and rejects empty cells', () {
    final p =
        Project(id: 'p', name: 'Awards')
          ..pairing = 'match'
          ..matchColumn = 'Image'
          ..images = [
            BackgroundAsset(
              id: '1',
              path: '/copied/123_portrait.png',
              name: 'portrait.png',
            ),
          ];
    expect(
      backgroundFor(p, Recipient(id: 'r', cells: {'Image': ''}), 0),
      isNull,
    );
    expect(
      backgroundFor(p, Recipient(id: 'r', cells: {'Image': 'trait.png'}), 0),
      isNull,
    );
    expect(
      backgroundFor(
        p,
        Recipient(id: 'r', cells: {'Image': 'portrait.png'}),
        0,
      )?.id,
      '1',
    );
  });
  test(
    'clean autosave does not overwrite a later dashboard trash action',
    () async {
      Get.testMode = true;
      final dir = await Directory.systemTemp.createTemp('bulk-dirty-');
      final db = AppDatabase.memory();
      final repo = ProjectRepository(db, dir);
      Get.put(repo);
      final flow = Get.put(ProjectFlowController());
      flow.open(Project(id: 'p', name: 'Awards'));
      flow.change(() => flow.p.name = 'Latest');
      await flow.flush();
      final stored = (await repo.all()).single..trashed = DateTime.now();
      await repo.save(stored);
      await flow.flush();
      expect((await repo.all()).single.trashed, isNotNull);
      Get.delete<ProjectFlowController>(force: true);
      await flow.flush();
      Get.reset();
      await db.close();
      await dir.delete(recursive: true);
    },
  );
}
