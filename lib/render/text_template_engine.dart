import 'package:intl/intl.dart';

class TextTemplateEngine {
  const TextTemplateEngine._();

  static TemplateResult resolve({
    required String template,
    required Map<String, String> row,
    required int index,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final missing = <String>[];
    final resolved = template.replaceAllMapped(RegExp(r'\{([^}]+)\}'), (match) {
      final token = match.group(1) ?? '';
      // Imported headers take priority over built-in date/sequence variables.
      final columnParts = token.split('|');
      final columnName = columnParts.first.trim();
      if (row.containsKey(columnName)) {
        final value = row[columnName] ?? '';
        if (value.isEmpty) missing.add(columnName);
        return _applyModifier(
          value,
          columnParts.length > 1
              ? columnParts.sublist(1).join('|').trim()
              : null,
        );
      }
      if (token == '#') {
        return (index + 1).toString();
      }
      if (token.startsWith('#:')) {
        final parts = token.split(':');
        final start = int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 1;
        final digits = int.tryParse(parts.elementAtOrNull(2) ?? '') ?? 1;
        return (start + index).toString().padLeft(digits, '0');
      }
      if (token == 'ABC' || token == 'abc') {
        final value = _letters(index, token == 'abc');
        return value;
      }
      if (token == 'date+') {
        return DateFormat(
          'dd MMM yyyy',
        ).format(current.add(Duration(days: index)));
      }
      if (token == 'today') {
        return DateFormat('dd MMM yyyy').format(current);
      }
      if (token == 'day') {
        return DateFormat('dd').format(current);
      }
      if (token == 'month') {
        return DateFormat('MMMM').format(current);
      }
      if (token == 'year') {
        return DateFormat('yyyy').format(current);
      }
      if (token == 'weekday') {
        return DateFormat('EEEE').format(current);
      }
      final pipe = token.split('|');
      final column = pipe.first.trim();
      final modifier =
          pipe.length > 1 ? pipe.sublist(1).join('|').trim() : null;
      var value = row[column];
      if (value == null || value.isEmpty) {
        missing.add(column);
        return '{$column}';
      }
      value = _applyModifier(value, modifier);
      return value;
    });
    return TemplateResult(resolved, missing.toSet().toList());
  }

  static String _applyModifier(String value, String? modifier) {
    if (modifier == null || modifier.isEmpty) {
      return value;
    }
    switch (modifier) {
      case 'upper':
        return value.toUpperCase();
      case 'lower':
        return value.toLowerCase();
      case 'title':
        return value
            .split(RegExp(r'\s+'))
            .map(
              (word) =>
                  word.isEmpty
                      ? word
                      : '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
            )
            .join(' ');
      default:
        final date = DateTime.tryParse(value);
        if (date != null && RegExp(r'[dMyE]').hasMatch(modifier)) {
          return DateFormat(modifier).format(date);
        }
        return value;
    }
  }

  static String _letters(int index, bool lower) {
    var n = index + 1;
    final chars = <String>[];
    while (n > 0) {
      n -= 1;
      chars.insert(0, String.fromCharCode(65 + (n % 26)));
      n ~/= 26;
    }
    final result = chars.join();
    return lower ? result.toLowerCase() : result;
  }
}

class TemplateResult {
  const TemplateResult(this.text, this.missingColumns);

  final String text;
  final List<String> missingColumns;
}

extension _ElementAtOrNull<T> on List<T> {
  T? elementAtOrNull(int index) =>
      index >= 0 && index < length ? this[index] : null;
}
