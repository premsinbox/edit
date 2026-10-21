import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../data/services/spreadsheet_service.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/variables.dart';
import '../../core/utils/feedback.dart';
import '../editor/project_flow_controller.dart';

class DataSheetController extends GetxController {
  final flow = Get.find<ProjectFlowController>();
  final busy = false.obs;
  Future<void> import() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'csv', 'tsv'],
      );
      final file = picked?.files.single;
      if (file?.path == null) {
        return;
      }
      busy.value = true;
      final sheets = await SpreadsheetService.decode(
        await File(file!.path!).readAsBytes(),
        file.extension!.toLowerCase(),
      );
      if (sheets.isEmpty) {
        throw const FormatException('This workbook is empty.');
      }
      busy.value = false;
      var sheet = sheets.keys.first;
      var header = 0;
      var merge = false;
      final ok = await Get.dialog<bool>(
        StatefulBuilder(
          builder:
              (context, set) => AlertDialog(
                title: const Text('Import spreadsheet'),
                content: SizedBox(
                  width: 500,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: sheet,
                          items:
                              sheets.keys
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (v) => set(() => sheet = v!),
                        ),
                        TextFormField(
                          initialValue: '1',
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Header row (starts at 1)',
                          ),
                          onChanged: (v) => header = (int.tryParse(v) ?? 1) - 1,
                        ),
                        CheckboxListTile(
                          value: merge,
                          onChanged: (v) => set(() => merge = v!),
                          title: const Text('Merge all sheets'),
                        ),
                        const SizedBox(height: 12),
                        for (final row in sheets[sheet]!.take(5))
                          Padding(
                            padding: const EdgeInsets.all(4),
                            child: Text(
                              row.join('  ·  '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Get.back(result: false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Get.back(result: true),
                    child: const Text('Import'),
                  ),
                ],
              ),
        ),
      );
      if (ok != true) {
        return;
      }
      final headers = <String>[];
      final rows = <Recipient>[];
      for (final data in merge ? sheets.values : [sheets[sheet]!]) {
        final converted = SpreadsheetService.convert(data, header);
        for (final h in converted.$1) {
          if (!headers.contains(h)) {
            headers.add(h);
          }
        }
        rows.addAll(converted.$2);
      }
      if (rows.isEmpty) {
        throw const FormatException('No data rows found below the header.');
      }
      flow.change(() {
        flow.p.headers = headers;
        flow.p.rows = rows;
        flow.p.overrides.clear();
        flow.p.sourceName = file.name;
        flow.page.value = 0;
      });
    } catch (e) {
      notice('Import failed: $e');
    } finally {
      busy.value = false;
    }
  }

  Set<String> get mappedColumns =>
      flow.p.layers
          .where((l) => l.type == 'text' || l.type == 'qr')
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
      () =>
          flow.p.changeLayer(LayerModel(id: newId(), text: '{$header}'), null),
    );
  }

  List<(String, String)> get issues {
    final p = flow.p;
    final list = <(String, String)>[];
    final templates = p.layers
        .where((l) => ['text', 'qr'].contains(l.type))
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
    final value = await askText(header, initial: row.cells[header] ?? '');
    if (value != null) {
      flow.change(() => row.cells[header] = value);
    }
  }

  Future<void> column() async {
    final value = await askText('Column name');
    if (value == null || value.trim().isEmpty) {
      return;
    }
    if (flow.p.headers.contains(value.trim())) {
      notice('A column with that name already exists');
      return;
    }
    flow.change(() => flow.p.headers.add(value.trim()));
  }

  void row() => flow.change(
    () => flow.p.rows.add(
      Recipient(id: newId(), cells: {for (final h in flow.p.headers) h: ''}),
    ),
  );
}

class DataSheetBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => DataSheetController());
  }
}
