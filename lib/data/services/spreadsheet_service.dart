import 'dart:convert';
import 'package:csv/csv.dart';
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';
import 'package:path/path.dart' as path;
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';
import '../../domain/entities/project.dart';

Map<String, List<List<String>>> decodeSpreadsheet(Map<String, dynamic> input) {
  final bytes = input['bytes'] as Uint8List;
  final ext = input['ext'] as String;
  if (ext == 'xlsx') {
    final workbook = Excel.decodeBytes(bytes);
    final cached = readFormulaCache(bytes);
    return workbook.tables.map(
      (name, sheet) => MapEntry(
        name,
        List.generate(
          sheet.rows.length,
          (r) => List.generate(sheet.rows[r].length, (c) {
            final cell = sheet.rows[r][c];
            return cell?.value is FormulaCellValue
                ? (cached[name]?['$r:$c'] ?? '')
                : (cell?.value?.toString() ?? '');
          }),
        ),
      ),
    );
  }
  var source = utf8
      .decode(bytes, allowMalformed: true)
      .replaceFirst('\ufeff', '');
  source = source.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  return {
    'Data':
        CsvToListConverter(
              fieldDelimiter: ext == 'tsv' ? '\t' : ',',
              eol: '\n',
              shouldParseNumbers: false,
            )
            .convert(source)
            .map((r) => r.map((v) => v.toString()).toList())
            .toList(),
  };
}

class SpreadsheetService {
  static Future<Map<String, List<List<String>>>> decode(
    Uint8List bytes,
    String ext,
  ) => compute(decodeSpreadsheet, {'bytes': bytes, 'ext': ext});
  static (List<String>, List<Recipient>) convert(
    List<List<String>> data,
    int header,
  ) {
    if (data.isEmpty || header < 0 || header >= data.length) {
      throw const FormatException('Choose a valid header row.');
    }
    final used = <String>{};
    final headers = <String>[];
    final width = data.fold<int>(0, (n, r) => n > r.length ? n : r.length);
    for (var i = 0; i < width; i++) {
      final base =
          i < data[header].length && data[header][i].trim().isNotEmpty
              ? data[header][i].trim()
              : 'Column ${i + 1}';
      var value = base;
      var suffix = 2;
      while (!used.add(value)) {
        value = '${base}_${suffix++}';
      }
      headers.add(value);
    }
    final stamp = newId();
    final rows = <Recipient>[];
    for (var i = header + 1; i < data.length; i++) {
      if (data[i].every((e) => e.trim().isEmpty)) {
        continue;
      }
      rows.add(
        Recipient(
          id: '${stamp}_$i',
          cells: {
            for (var c = 0; c < headers.length; c++)
              headers[c]: c < data[i].length ? data[i][c] : '',
          },
        ),
      );
    }
    return (headers, rows);
  }
}

Map<String, Map<String, String>> readFormulaCache(Uint8List bytes) {
  final zip = ZipDecoder().decodeBytes(bytes);
  XmlDocument? xml(String name) {
    final file = zip.findFile(name);
    return file == null ? null : XmlDocument.parse(utf8.decode(file.content));
  }

  final workbook = xml('xl/workbook.xml'),
      relations = xml('xl/_rels/workbook.xml.rels');
  if (workbook == null || relations == null) {
    return {};
  }
  final targets = {
    for (final relation in relations.findAllElements('Relationship'))
      relation.getAttribute('Id'): relation.getAttribute('Target'),
  };
  final shared =
      xml('xl/sharedStrings.xml')
          ?.findAllElements('si')
          .map((e) => e.findAllElements('t').map((t) => t.innerText).join())
          .toList() ??
      <String>[];
  final result = <String, Map<String, String>>{};
  for (final sheet in workbook.findAllElements('sheet')) {
    final target = targets[sheet.getAttribute('r:id')];
    if (target == null) {
      continue;
    }
    final sheetPath =
        target.startsWith('/')
            ? target.substring(1)
            : path.posix.normalize(path.posix.join('xl', target));
    final data = xml(sheetPath);
    final cells = <String, String>{};
    for (final cell in data?.findAllElements('c') ?? <XmlElement>[]) {
      if (cell.getElement('f') == null) {
        continue;
      }
      final reference = cell.getAttribute('r') ?? '';
      final match = RegExp(r'^([A-Z]+)([0-9]+)$').firstMatch(reference);
      if (match == null) {
        continue;
      }
      var column = 0;
      for (final char in match[1]!.codeUnits) {
        column = column * 26 + char - 64;
      }
      var value = cell.getElement('v')?.innerText ?? '';
      if (cell.getAttribute('t') == 's') {
        final n = int.tryParse(value);
        value = n != null && n < shared.length ? shared[n] : '';
      }
      cells['${int.parse(match[2]!) - 1}:${column - 1}'] = value;
    }
    result[sheet.getAttribute('name') ?? ''] = cells;
  }
  return result;
}
