import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:csv/csv.dart';
import 'package:xml/xml.dart';
import 'package:path/path.dart' as p;

import '../models/imported_sheet.dart';

class TabularParser {
  const TabularParser._();

  static Future<ImportedWorkbook> parseBytes({
    required Uint8List bytes,
    required String fileName,
  }) {
    return Isolate.run(() => _parseBytesSync(bytes, fileName));
  }

  static ImportedWorkbook _parseBytesSync(Uint8List bytes, String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.xlsx')) {
      return _parseXlsx(bytes);
    }
    if (!lower.endsWith('.csv') && !lower.endsWith('.tsv')) {
      throw const FormatException('Use a CSV, TSV or Excel .xlsx file.');
    }
    final content = utf8.decode(bytes).replaceFirst(RegExp('^\uFEFF'), '');
    final delimiter = lower.endsWith('.tsv') ? '\t' : _detectDelimiter(content);
    final rows = Csv(
      fieldDelimiter: delimiter,
      autoDetect: false,
      dynamicTyping: false,
    ).decode(content);
    return ImportedWorkbook(
      sheets: [
        ImportedSheet(
          name: lower.endsWith('.tsv') ? 'TSV import' : 'CSV import',
          rows:
              rows
                  .map(
                    (row) => row.map((cell) => cell?.toString() ?? '').toList(),
                  )
                  .toList(),
        ),
      ],
    );
  }

  static String _detectDelimiter(String content) {
    final counts = {',': 0, ';': 0, '\t': 0};
    var quoted = false;
    for (var i = 0; i < content.length; i++) {
      final char = content[i];
      if (char == '"') {
        if (quoted && i + 1 < content.length && content[i + 1] == '"') {
          i++;
        } else {
          quoted = !quoted;
        }
      } else if (!quoted) {
        if (char == '\n' || char == '\r') break;
        if (counts.containsKey(char)) counts[char] = counts[char]! + 1;
      }
    }
    return counts.keys.reduce((a, b) => counts[b]! > counts[a]! ? b : a);
  }

  static ImportedWorkbook _parseXlsx(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    String? entry(String name) {
      final file = archive.findFile(name);
      return file == null ? null : utf8.decode(file.content as List<int>);
    }

    final sharedStrings = <String>[];
    final sharedXml = entry('xl/sharedStrings.xml');
    if (sharedXml != null) {
      final doc = XmlDocument.parse(sharedXml);
      for (final si in doc.findAllElements('si')) {
        final parts = si.findAllElements('t').map((node) => node.innerText);
        sharedStrings.add(parts.join());
      }
    }

    final workbookXml = entry('xl/workbook.xml');
    final relsXml = entry('xl/_rels/workbook.xml.rels');
    final relMap = <String, String>{};
    if (relsXml != null) {
      final rels = XmlDocument.parse(relsXml);
      for (final rel in rels.findAllElements('Relationship')) {
        final id = rel.getAttribute('Id');
        final target = rel.getAttribute('Target');
        if (id != null && target != null) {
          relMap[id] = p.posix.normalize(
            target.startsWith('/')
                ? target.substring(1)
                : target.startsWith('xl/')
                ? target
                : 'xl/$target',
          );
        }
      }
    }

    final sheets = <ImportedSheet>[];
    if (workbookXml != null) {
      final doc = XmlDocument.parse(workbookXml);
      for (final sheet in doc.findAllElements('sheet')) {
        final name = sheet.getAttribute('name') ?? 'Sheet ${sheets.length + 1}';
        final rid = sheet.getAttribute('r:id') ?? sheet.getAttribute('id');
        final path = rid == null ? null : relMap[rid];
        final xml = path == null ? null : entry(path);
        if (xml != null) {
          sheets.add(
            ImportedSheet(
              name: name,
              rows: _parseWorksheet(xml, sharedStrings),
            ),
          );
        }
      }
    }

    if (sheets.isEmpty) {
      final fallback =
          archive.files
              .where((file) => file.name.startsWith('xl/worksheets/sheet'))
              .toList();
      for (final file in fallback) {
        sheets.add(
          ImportedSheet(
            name: file.name.split('/').last.replaceAll('.xml', ''),
            rows: _parseWorksheet(
              utf8.decode(file.content as List<int>),
              sharedStrings,
            ),
          ),
        );
      }
    }
    if (sheets.isEmpty) {
      throw const FormatException('This workbook has no readable worksheets.');
    }
    return ImportedWorkbook(sheets: sheets);
  }

  static List<List<String>> _parseWorksheet(
    String xml,
    List<String> sharedStrings,
  ) {
    final doc = XmlDocument.parse(xml);
    final rows = <List<String>>[];
    for (final row in doc.findAllElements('row')) {
      final values = <int, String>{};
      var maxIndex = 0;
      for (final cell in row.findElements('c')) {
        final ref = cell.getAttribute('r') ?? '';
        final index = _columnIndex(ref);
        maxIndex = index > maxIndex ? index : maxIndex;
        values[index] = _cellValue(cell, sharedStrings);
      }
      rows.add(
        List.generate(
          maxIndex,
          (index) => values[index + 1] ?? '',
          growable: false,
        ),
      );
    }
    return rows;
  }

  static String _cellValue(XmlElement cell, List<String> sharedStrings) {
    final type = cell.getAttribute('t');
    if (type == 'inlineStr') {
      return cell.findAllElements('t').map((node) => node.innerText).join();
    }
    final value = cell.findElements('v').firstOrNull?.innerText ?? '';
    if (type == 's') {
      final index = int.tryParse(value) ?? -1;
      return index >= 0 && index < sharedStrings.length
          ? sharedStrings[index]
          : '';
    }
    return value;
  }

  static int _columnIndex(String ref) {
    var result = 0;
    for (final codeUnit in ref.codeUnits) {
      final char = String.fromCharCode(codeUnit).toUpperCase();
      if (char.codeUnitAt(0) < 65 || char.codeUnitAt(0) > 90) {
        break;
      }
      result = result * 26 + char.codeUnitAt(0) - 64;
    }
    return result == 0 ? 1 : result;
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
