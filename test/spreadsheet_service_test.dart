import 'dart:convert';
import 'dart:typed_data';

import 'package:bulk_certificate_editor/data/services/spreadsheet_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Spreadsheet import', () {
    test(
      'CSV preserves quoted delimiters, multiline cells and leading zeros',
      () {
        final decoded = decodeSpreadsheet({
          'bytes': Uint8List.fromList(
            utf8.encode(
              '\ufeffName,Code,Notes\r\n"Ada, A.",001,"First\r\nSecond"',
            ),
          ),
          'ext': 'csv',
        });
        expect(decoded['Data'], [
          ['Name', 'Code', 'Notes'],
          ['Ada, A.', '001', 'First\nSecond'],
        ]);
      },
    );

    test('TSV uses tab delimiters and normalizes old Mac line endings', () {
      final decoded = decodeSpreadsheet({
        'bytes': Uint8List.fromList(utf8.encode('Name\tCode\rAda\t007')),
        'ext': 'tsv',
      });
      expect(decoded['Data'], [
        ['Name', 'Code'],
        ['Ada', '007'],
      ]);
    });

    test(
      'normalizes duplicate and blank headers, including generated collisions',
      () {
        final (headers, rows) = SpreadsheetService.convert([
          ['Report heading'],
          [' Name ', 'Name', 'Name_2', '', 'Column 4'],
          ['Ada', 'Lovelace', 'Math', 'London', 'UK', 'Extra'],
          ['Grace'],
          [' ', '', ''],
        ], 1);
        expect(headers, [
          'Name',
          'Name_2',
          'Name_2_2',
          'Column 4',
          'Column 4_2',
          'Column 6',
        ]);
        expect(rows, hasLength(2));
        expect(rows.first.cells, {
          'Name': 'Ada',
          'Name_2': 'Lovelace',
          'Name_2_2': 'Math',
          'Column 4': 'London',
          'Column 4_2': 'UK',
          'Column 6': 'Extra',
        });
        expect(rows.last.cells['Name'], 'Grace');
        expect(rows.last.cells['Column 6'], '');
        expect(rows.map((row) => row.id).toSet(), hasLength(2));
        expect(rows.every((row) => row.enabled), isTrue);
      },
    );

    test('rejects an empty sheet or an invalid header row', () {
      expect(() => SpreadsheetService.convert([], 0), throwsFormatException);
      expect(
        () => SpreadsheetService.convert([
          ['Name'],
        ], -1),
        throwsFormatException,
      );
      expect(
        () => SpreadsheetService.convert([
          ['Name'],
        ], 1),
        throwsFormatException,
      );
    });
  });
}
