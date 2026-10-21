import 'package:bulk_certificate_editor/core/utils/variables.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Variables', () {
    test('resolves row fields, case modifiers and unknown placeholders', () {
      expect(
        Variables.resolve(
          '{Name|title} / {Name|upper} / {Name|lower} / {Unknown}',
          {'Name': 'aDA loVELACE'},
          0,
          'Awards',
        ),
        'Ada Lovelace / ADA LOVELACE / ada lovelace / {Unknown}',
      );
    });

    test('resolves counters, spreadsheet letters and project name', () {
      expect(
        Variables.resolve(
          '{#} / {#:100:5} / {ABC} / {abc} / {project}',
          {},
          26,
          'Class of 2026',
        ),
        '27 / 00126 / AA / aa / Class of 2026',
      );
      expect(Variables.letters(25), 'z');
      expect(Variables.letters(701), 'zz');
      expect(Variables.letters(702), 'aaa');
    });

    test(
      'date variables and formats are deterministic with a supplied clock',
      () {
        final now = DateTime(2026, 12, 31);
        expect(
          Variables.resolve(
            '{today} / {date+} / {day}-{month}-{year} / {Issued|dd/MM/yyyy}',
            {'Issued': '2026-10-20'},
            1,
            'Awards',
            now: now,
          ),
          '31 Dec 2026 / 01 Jan 2027 / 31-12-2026 / 20/10/2026',
        );
        expect(Variables.formatDate('46315', 'yyyy-MM-dd'), '2026-10-20');
        expect(Variables.formatDate('not a date', 'yyyy-MM-dd'), 'not a date');
      },
    );

    test('row data takes precedence over a built-in with the same name', () {
      expect(
        Variables.resolve(
          '{project} / {today}',
          {'project': 'Customer field', 'today': 'Imported date'},
          0,
          'Project title',
        ),
        'Customer field / Imported date',
      );
    });

    test('missing fields excludes built-ins and deduplicates names', () {
      expect(
        Variables.missing(
          '{Name} {Missing|upper} {Missing} {#} {#:100:4} {ABC} {today} {project}',
          ['Name'],
        ),
        {'Missing'},
      );
    });
  });

  group('Export filenames', () {
    test('removes unsafe characters and trailing Windows punctuation', () {
      expect(
        sanitizeFilename('A/B:C*D?E"F<G>H|I\\J\n'),
        'A_B_C_D_E_F_G_H_I_J_',
      );
      expect(sanitizeFilename('  Award name...  '), 'Award name');
      expect(sanitizeFilename('...'), 'certificate');
      expect(sanitizeFilename('   '), 'certificate');
    });

    test('escapes reserved device names and limits length', () {
      expect(sanitizeFilename('CON'), '_CON');
      expect(sanitizeFilename('lpt9.pdf'), '_lpt9.pdf');
      expect(sanitizeFilename('contest'), 'contest');
      expect(sanitizeFilename('A' * 200), 'A' * 150);
    });

    test(
      'unique names account for collisions after sanitizing and case folding',
      () {
        final names = UniqueNames();
        expect(names.take('Ada/Award'), 'Ada_Award');
        expect(names.take('ada:award'), 'ada_award_2');
        expect(names.take('Ada_Award'), 'Ada_Award_3');
        expect(names.take('Ada_Award_2'), 'Ada_Award_2_2');
      },
    );
  });
}
