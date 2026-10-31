import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'spreadsheet_import_sheet.dart';
import '../../data/services/code_service.dart';
import 'package:get/get.dart';
import '../../data/services/spreadsheet_service.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/variables.dart';
import '../../core/utils/feedback.dart';
import '../../core/widgets/app_sheet.dart';
import '../editor/project_flow_controller.dart';

class DataSheetController extends GetxController {
  final flow = Get.find<ProjectFlowController>();
  final busy = false.obs;
  final activeColumn = ''.obs;
  late Worker _columns;
  @override
  void onInit() {
    super.onInit();
    activeColumn.value = flow.p.headers.firstOrNull ?? '';
    _columns = ever(flow.revision, (_) {
      if (!flow.p.headers.contains(activeColumn.value)) {
        activeColumn.value = flow.p.headers.firstOrNull ?? '';
      }
    });
  }

  @override
  void onClose() {
    _columns.dispose();
    super.onClose();
  }

  Future<void> import() async {
    if (busy.value) return;
    busy.value = true;
    final project = flow.p;
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'csv', 'tsv'],
      );
      final file = picked?.files.single;
      if (file?.path == null ||
          isClosed ||
          !identical(flow.project.value, project)) {
        return;
      }
      final sheets = await SpreadsheetService.decode(
        await File(file!.path!).readAsBytes(),
        file.extension?.toLowerCase() ?? '',
      );
      if (isClosed || !identical(flow.project.value, project)) return;
      if (sheets.isEmpty) {
        throw const FormatException('This workbook is empty.');
      }
      final imported = await openSpreadsheetImport(sheets);
      if (imported == null ||
          isClosed ||
          !identical(flow.project.value, project)) {
        return;
      }
      final (headers, rows) = imported;
      replaceData(headers, rows, file.name);
    } catch (e) {
      notice('Import failed: $e');
    } finally {
      busy.value = false;
    }
  }

  int _codeRevision = -1;
  Map<String, List<String>> _codeErrors = {};
  Map<String, List<String>> get codeErrors {
    if (_codeRevision != flow.revision.value) {
      _codeRevision = flow.revision.value;
      _codeErrors = CodeService.validate(flow.p);
    }
    return _codeErrors;
  }

  void replaceData(List<String> headers, List<Recipient> rows, String source) {
    flow.change(() {
      flow.p.headers = headers;
      flow.p.rows = rows;
      flow.p.overrides.clear();
      flow.p.customFilenames.clear();
      flow.p.ignoredIssues.clear();
      flow.p.sourceName = source;
      flow.page.value = 0;
      flow.selectedPages.clear();
      activeColumn.value = headers.firstOrNull ?? '';
      if (!headers.contains(flow.p.filenameColumn)) {
        flow.p.filenameColumn = headers.firstOrNull ?? '';
      }
      if (flow.p.isCodeGeneration && headers.isNotEmpty) {
        for (final layer in flow.p.layers.where((l) => l.isCode)) {
          if (Variables.missing(layer.text, headers).isNotEmpty) {
            layer.text = '{${headers.first}}';
          }
        }
      }
    });
  }

  Set<String> get mappedColumns =>
      flow.p.layers
          .where((l) => l.type == 'text' || l.isCode)
          .expand(
            (l) => Variables.pattern
                .allMatches(l.text)
                .map((m) => m[1]!.split('|').first),
          )
          .toSet();
  void mapColumn(String header) {
    if (mappedColumns.contains(header)) {
      return;
    }
    flow.change(
      () => flow.p.changeLayer(
        LayerModel(
          id: newId(),
          text: '{$header}',
          size: 64,
          bold: true,
          h: .16,
        ),
        null,
      ),
    );
  }

  List<(String, String)> get issues {
    final p = flow.p;
    final list = <(String, String)>[];
    final rowNumbers = {
      for (var i = 0; i < p.rows.length; i++) p.rows[i].id: i + 1,
    };
    for (final e in codeErrors.entries.take(100)) {
      list.add(('error', 'Row ${rowNumbers[e.key]}: ${e.value.join(' ')}'));
    }
    if (codeErrors.length > 100) {
      list.add((
        'error',
        '${codeErrors.length - 100} more rows need code corrections. Check the marked values.',
      ));
    }
    final templates = p.layers
        .where((l) => l.type == 'text' || l.isCode)
        .map((l) => l.text)
        .join(' ');
    for (final missing in Variables.missing(templates, p.headers)) {
      list.add(('error', 'Missing column: $missing'));
    }
    final used =
        Variables.pattern
            .allMatches(templates)
            .map((m) => m[1]!.split('|').first)
            .toSet();
    for (final h in p.headers) {
      if (!used.contains(h)) {
        list.add(('info', 'Unused column: $h'));
      }
      if (p.activeRows.any((r) => (r.cells[h] ?? '').trim().isEmpty)) {
        list.add(('warning', 'Empty cells in $h'));
      }
    }
    if (p.headers.isNotEmpty) {
      final names =
          p.activeRows
              .map((r) => r.cells[p.headers.first] ?? '')
              .where((s) => s.isNotEmpty)
              .toList();
      if (names.toSet().length != names.length) {
        list.add(('warning', 'Duplicate names in ${p.headers.first}'));
      }
    }
    return list.where((i) => !p.ignoredIssues.contains(i.$2)).toList();
  }

  Future<void> edit(Recipient row, String header) async {
    final project = flow.p;
    final value = await askText(header, initial: row.cells[header] ?? '');
    if (value == null ||
        isClosed ||
        !identical(flow.project.value, project) ||
        !flow.p.headers.contains(header)) {
      return;
    }
    final current = flow.p.rows.where((item) => item.id == row.id).firstOrNull;
    if (current != null) flow.change(() => current.cells[header] = value);
  }

  Future<void> column() async {
    final project = flow.p;
    final value = await askText('Column name');
    if (value == null ||
        value.trim().isEmpty ||
        isClosed ||
        !identical(flow.project.value, project)) {
      return;
    }
    if (flow.p.headers.contains(value.trim())) {
      notice('A column with that name already exists');
      return;
    }
    flow.change(() => flow.p.headers.add(value.trim()));
    activeColumn.value = value.trim();
  }

  void row() {
    flow.change(() {
      if (flow.p.headers.isEmpty) {
        flow.p.headers = [flow.p.isCodeGeneration ? 'Code' : 'Name'];
        activeColumn.value = flow.p.headers.first;
      }
      flow.p.rows.add(
        Recipient(id: newId(), cells: {for (final h in flow.p.headers) h: ''}),
      );
    });
  }

  void deleteRow(Recipient row) {
    flow.change(() {
      flow.p.rows.removeWhere((r) => r.id == row.id);
      flow.p.overrides.remove(row.id);
      flow.p.customFilenames.remove(row.id);
      flow.selectedPages.remove(row.id);
      flow.page.value =
          flow.p.activeRows.isEmpty
              ? 0
              : flow.page.value.clamp(0, flow.p.activeRows.length - 1);
    });
  }

  Future<void> clearData() async {
    final project = flow.p;
    final ok = await showAppSheet<bool>(
      'Clear spreadsheet data?',
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Remove this dataset and page-specific edits. Your master design stays available for fresh data.',
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Clear data'),
          ),
        ],
      ),
    );
    if (ok == true && !isClosed && identical(flow.project.value, project)) {
      flow.change(() {
        flow.p.rows.clear();
        flow.p.headers.clear();
        flow.p.overrides.clear();
        flow.p.customFilenames.clear();
        flow.p.ignoredIssues.clear();
        flow.p.sourceName = '';
        flow.page.value = 0;
        flow.selectedPages.clear();
        activeColumn.value = '';
      });
    }
  }

  Future<void> manageColumn(String name) async {
    final project = flow.p;
    final action = await chooseOption(name, {
      'rename': 'Rename column',
      'delete': 'Delete column',
    });
    if (isClosed ||
        !identical(flow.project.value, project) ||
        !flow.p.headers.contains(name)) {
      return;
    }
    if (action == 'delete') {
      flow.change(() {
        flow.p.headers.remove(name);
        if (flow.p.matchColumn == name) flow.p.matchColumn = '';
        if (flow.p.filenameColumn == name) {
          flow.p.filenameColumn = flow.p.headers.firstOrNull ?? '';
        }
        for (final row in flow.p.rows) {
          row.cells.remove(name);
        }
        activeColumn.value = flow.p.headers.firstOrNull ?? '';
      });
    } else if (action == 'rename') {
      final value = await askText('Rename column', initial: name);
      if (value == null ||
          value.trim().isEmpty ||
          value == name ||
          isClosed ||
          !identical(flow.project.value, project) ||
          !flow.p.headers.contains(name)) {
        return;
      }
      final next = value.trim();
      if (flow.p.headers.contains(next)) {
        notice('This column already exists');
        return;
      }
      flow.change(() {
        final p = flow.p;
        p.headers[p.headers.indexOf(name)] = next;
        for (final row in p.rows) {
          row.cells[next] = row.cells.remove(name) ?? '';
        }
        final pattern = RegExp('\\{${RegExp.escape(name)}(?=[|}])');
        for (final l in p.layers) {
          l.text = l.text.replaceAll(pattern, '{$next');
          l.code.labelText = l.code.labelText.replaceAll(pattern, '{$next');
          if (l.column == name) {
            l.column = next;
          }
        }
        for (final diff in p.overrides.values) {
          for (final l in diff.values) {
            if (l['text'] is String) {
              l['text'] = (l['text'] as String).replaceAll(pattern, '{$next');
            }
            if (l['code'] is Map && l['code']['labelText'] is String) {
              l['code']['labelText'] = (l['code']['labelText'] as String)
                  .replaceAll(pattern, '{$next');
            }
            if (l['column'] == name) {
              l['column'] = next;
            }
          }
        }
        if (p.filenameColumn == name) p.filenameColumn = next;
        if (p.matchColumn == name) {
          p.matchColumn = next;
        }
        activeColumn.value = next;
      });
    }
  }
}

class DataSheetBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => DataSheetController());
  }
}
