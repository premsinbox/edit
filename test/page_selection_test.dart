import 'package:flutter_test/flutter_test.dart';
import 'package:bulk_certificate_editor/core/utils/page_selection.dart';

void main() {
  test('page ranges deduplicate and retain document order', () {
    expect(PageSelection.parse('5, 1-3, 2, 7–8', 8), {0, 1, 2, 4, 6, 7});
  });
  test('invalid empty, reversed and out-of-range values are rejected', () {
    for (final value in [
      '',
      '0',
      '1-9',
      '3-1',
      '1,',
      'x',
      '1.5',
      '99999999999999999999999999',
    ]) {
      expect(
        () => PageSelection.parse(value, 8),
        throwsFormatException,
        reason: value,
      );
    }
  });
}
