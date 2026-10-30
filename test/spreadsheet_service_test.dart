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

    test(
      'merge maps reordered and case-normalized columns without losing records',
      () async {
        final sheets = {
          'First': [
            ['Name', 'Code'],
            ['Ada', '001'],
            ['Name', 'Code'],
            ['', ''],
          ],
          'Blank': <List<String>>[],
          'Second': [
            [' code ', ' NAME ', 'Extra'],
            ['002', 'Grace', 'Keep me'],
          ],
        };
        final (headers, rows) = SpreadsheetService.merge(sheets, [
          'Second',
          'Blank',
          'First',
        ], {});
        expect(headers, ['Name', 'Code', 'Extra']);
        expect(rows.map((r) => r.cells).toList(), [
          {'Name': 'Ada', 'Code': '001', 'Extra': ''},
          {'Name': 'Grace', 'Code': '002', 'Extra': 'Keep me'},
        ]);
        expect(rows.map((r) => r.id).toSet(), hasLength(2));
        final asyncResult = await SpreadsheetService.mergeAsync(sheets, [
          'First',
          'Second',
        ], {});
        expect(asyncResult.$1, headers);
        expect(asyncResult.$2.map((r) => r.cells), rows.map((r) => r.cells));
      },
    );
    test(
      'merge supports independent header rows and rejects bad selections',
      () {
        final sheets = {
          'A': [
            ['Title'],
            ['Name'],
            ['Ada'],
          ],
          'B': [
            ['Name'],
            ['Grace'],
          ],
        };
        expect(
          SpreadsheetService.merge(
            sheets,
            ['A', 'B'],
            {'A': 1},
          ).$2.map((r) => r.cells['Name']),
          ['Ada', 'Grace'],
        );
        for (final selected in [
          <String>[],
          ['Missing'],
        ]) {
          expect(
            () => SpreadsheetService.merge(sheets, selected, {}),
            throwsFormatException,
          );
        }
        expect(
          () => SpreadsheetService.merge(sheets, ['A'], {'A': 99}),
          throwsFormatException,
        );
        expect(
          () => decodeSpreadsheet({'bytes': Uint8List(0), 'ext': 'csv'}),
          throwsFormatException,
        );
        expect(
          () => decodeSpreadsheet({
            'bytes': Uint8List.fromList([1]),
            'ext': 'pdf',
          }),
          throwsFormatException,
        );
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
