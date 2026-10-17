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
    return rows[headerRow].map((item) => item.trim()).toList();
  }
}
