import '../../domain/entities/project.dart';
import 'variables.dart';

class OutputNames {
  static String base(Project p) {
    final value = p.sourceName.trim().replaceFirst(RegExp(r'\.[^.]+$'), '');
    return sanitizeFilename(value.isEmpty ? 'Image' : value);
  }

  static String label(Project p, Recipient row, int index) {
    final fallback =
        '${p.filenameBase.trim().isEmpty ? base(p) : p.filenameBase.trim()} ${index + 1}';
    final value = switch (p.filenameMode) {
      'column' => row.cells[p.filenameColumn]?.trim() ?? '',
      'custom' => p.customFilenames[row.id]?.trim() ?? '',
      _ => fallback,
    };
    return sanitizeFilename(
      (value.isEmpty ? fallback : value).replaceFirst(
        RegExp(r'\.(png|jpe?g|pdf|zip)$', caseSensitive: false),
        '',
      ),
    );
  }

  static Map<String, String> all(Project p) {
    final names = UniqueNames();
    final rows = p.activeRows;
    return {
      for (var i = 0; i < rows.length; i++)
        rows[i].id: names.take(label(p, rows[i], i)),
    };
  }
}
