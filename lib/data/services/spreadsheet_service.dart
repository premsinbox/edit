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
  if (!['xlsx', 'csv', 'tsv'].contains(ext)) {
    throw const FormatException('Use an XLSX, CSV or TSV file.');
  }
  if (bytes.isEmpty) throw const FormatException('This spreadsheet is empty.');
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
  static (List<String>, List<Recipient>) merge(
    Map<String, List<List<String>>> sheets,
    List<String> selected,
    Map<String, int> headerRows,
  ) {
    if (selected.isEmpty) {
      throw const FormatException('Choose at least one worksheet.');
    }
    if (selected.any((name) => !sheets.containsKey(name))) {
      throw const FormatException('A selected worksheet is unavailable.');
    }
    final headers = <String>[], rows = <Recipient>[];
    final canonical = <String, String>{};
    final stamp = newId();
    String key(String value) =>
        value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
    // Workbook order is preserved, even when checkboxes were selected out of order.
    for (final name in sheets.keys.where(selected.toSet().contains)) {
      final data = sheets[name]!;
      if (data.isEmpty || data.every((r) => r.every((v) => v.trim().isEmpty))) {
        continue;
      }
      final (columns, records) = convert(data, headerRows[name] ?? 0);
      final mapped = <String, String>{};
      for (final column in columns) {
        final normalized = key(column);
        canonical.putIfAbsent(normalized, () {
          headers.add(column);
          return column;
        });
        mapped[column] = canonical[normalized]!;
      }
      for (final record in records) {
        rows.add(
          Recipient(
            id: '${stamp}_${rows.length}',
            cells: {
              for (final cell in record.cells.entries)
                mapped[cell.key]!: cell.value,
            },
          ),
        );
      }
    }
    if (rows.isEmpty) {
      throw const FormatException(
        'No data rows found below the selected headers.',
      );
    }
    for (final row in rows) {
      for (final header in headers) {
        row.cells.putIfAbsent(header, () => '');
      }
    }
    return (headers, rows);
  }

  static Future<(List<String>, List<Recipient>)> mergeAsync(
    Map<String, List<List<String>>> sheets,
    List<String> selected,
    Map<String, int> headerRows,
  ) async {
    final result = await compute(_mergeWorkbook, {
      'sheets': sheets,
      'selected': selected,
      'headers': headerRows,
    });
    return (
      List<String>.from(result['headers']),
      (result['rows'] as List)
          .map((r) => Recipient.fromJson(Map<String, dynamic>.from(r)))
          .toList(),
    );
  }

  static (List<String>, List<Recipient>) convert(
    List<List<String>> data,
    int header,
  ) {
    if (data.isEmpty || header < 0 || header >= data.length) {
      throw const FormatException('Choose a valid header row.');
    }
    if (data[header].every((v) => v.trim().isEmpty)) {
      throw const FormatException('Choose a non-empty header row.');
    }
    final used = <String>{};
    final headers = <String>[];
    final width = data.fold<int>(0, (n, r) => n > r.length ? n : r.length);
    for (var i = 0; i < width; i++) {
      final base =
          i < data[header].length && data[header][i].trim().isNotEmpty
              ? data[header][i].trim().replaceAll(RegExp(r'\s+'), ' ')
              : 'Column ${i + 1}';
      var value = base;
      var suffix = 2;
      while (!used.add(value.toLowerCase())) {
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
      if (List.generate(
            width,
            (c) => c < data[i].length ? data[i][c].trim().toLowerCase() : '',
          ).join('\u0000') ==
          List.generate(
            width,
            (c) =>
                c < data[header].length
                    ? data[header][c].trim().toLowerCase()
                    : '',
          ).join('\u0000')) {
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

Map<String, dynamic> _mergeWorkbook(Map<String, dynamic> input) {
  final (headers, rows) = SpreadsheetService.merge(
    input['sheets'] as Map<String, List<List<String>>>,
    List<String>.from(input['selected']),
    Map<String, int>.from(input['headers']),
  );
  return {'headers': headers, 'rows': rows.map((r) => r.toJson()).toList()};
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
