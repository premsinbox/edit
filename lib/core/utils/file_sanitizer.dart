class FileSanitizer {
  const FileSanitizer._();

  static String clean(String value, {String fallback = 'certificate'}) {
    final cleaned =
        value
            .replaceAll(RegExp(r'[\\/:*?"<>|]'), '')
            .replaceAll(RegExp(r'\s+'), '_')
            .trim();
    return cleaned.isEmpty ? fallback : cleaned;
  }

  static String unique(String base, Set<String> used) {
    var candidate = base;
    var count = 2;
    while (used.contains(candidate.toLowerCase())) {
      candidate = '${base}_$count';
      count += 1;
    }
    used.add(candidate.toLowerCase());
    return candidate;
  }
}
