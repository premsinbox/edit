class ImportedWorkbook {
  const ImportedWorkbook({required this.sheets});

  final List<ImportedSheet> sheets;
}

class ImportedSheet {
  const ImportedSheet({required this.name, required this.rows});

  final String name;
  final List<List<String>> rows;

  List<String> headersAt(int headerRow) {
    if (rows.isEmpty || headerRow < 0 || headerRow >= rows.length) {
      return const [];
    }
    final width = rows
        .skip(headerRow)
        .fold<int>(0, (width, row) => row.length > width ? row.length : width);
    final used = <String>{};
    return List.generate(width, (index) {
      final raw =
          index < rows[headerRow].length
              ? rows[headerRow][index].replaceAll('\uFEFF', '').trim()
              : '';
      // Braces and pipes have meaning in template expressions.
      final base = (raw.isEmpty ? 'Column ${index + 1}' : raw).replaceAll(
        RegExp(r'[{}|]'),
        '_',
      );
      var name = base;
      var suffix = 2;
      while (!used.add(name)) {
        name = '$base ($suffix)';
        suffix++;
      }
      return name;
    });
  }

  List<Map<String, String>> recordsAt(int headerRow) {
    final headers = headersAt(headerRow);
    if (headers.isEmpty) return const [];
    return [
      for (final row in rows.skip(headerRow + 1))
        if (row.any((value) => value.trim().isNotEmpty))
          {
            for (var i = 0; i < headers.length; i++)
              headers[i]: i < row.length ? row[i] : '',
          },
    ];
  }
}
