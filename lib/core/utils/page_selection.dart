class PageSelection {
  /// Input is one-based; returned indexes use document order and contain no duplicates.
  static Set<int> parse(String input, int count) {
    if (input.trim().isEmpty) {
      throw const FormatException('Enter pages such as 1–3, 5.');
    }
    final pages = <int>{};
    for (final token in input.split(',')) {
      final match = RegExp(
        r'^\s*(\d+)\s*(?:[-–]\s*(\d+)\s*)?$',
      ).firstMatch(token);
      if (match == null) {
        throw const FormatException(
          'Use page numbers or ranges such as 1-3, 5.',
        );
      }
      final start = int.tryParse(match[1]!) ?? 0,
          end = int.tryParse(match[2] ?? match[1]!) ?? 0;
      if (start < 1 || end < start || end > count) {
        throw FormatException(
          'Pages must be between 1 and $count, in ascending ranges.',
        );
      }
      for (var n = start; n <= end; n++) {
        pages.add(n - 1);
      }
    }
    return (pages.toList()..sort()).toSet();
  }
}
