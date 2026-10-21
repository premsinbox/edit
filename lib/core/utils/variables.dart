import 'package:intl/intl.dart';

class Variables {
  static final pattern = RegExp(r'\{([^{}]+)\}');
  static const builtIns = {
    '#',
    'ABC',
    'abc',
    'today',
    'date+',
    'day',
    'month',
    'year',
    'project',
  };
  static String resolve(
    String template,
    Map<String, String> row,
    int index,
    String project, {
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    return template.replaceAllMapped(pattern, (m) {
      final parts = m[1]!.split('|');
      final key = parts.first;
      String value;
      if (row.containsKey(key)) {
        value = row[key]!;
      } else if (key.startsWith('#')) {
        final counter = key.split(':');
        value = ((counter.length > 1 ? int.tryParse(counter[1]) ?? 1 : 1) +
                index)
            .toString()
            .padLeft(
              counter.length > 2
                  ? (int.tryParse(counter[2]) ?? 0).clamp(0, 100)
                  : 0,
              '0',
            );
      } else {
        value = switch (key) {
          'ABC' => letters(index).toUpperCase(),
          'abc' => letters(index),
          'today' => DateFormat('dd MMM yyyy').format(today),
          'date+' => DateFormat(
            'dd MMM yyyy',
          ).format(today.add(Duration(days: index))),
          'day' => '${today.day}',
          'month' => '${today.month}',
          'year' => '${today.year}',
          'project' => project,
          _ => m[0]!,
        };
      }
      if (parts.length < 2) {
        return value;
      }
      return switch (parts[1]) {
        'upper' => value.toUpperCase(),
        'lower' => value.toLowerCase(),
        'title' => value
            .split(' ')
            .map(
              (w) =>
                  w.isEmpty
                      ? w
                      : w[0].toUpperCase() + w.substring(1).toLowerCase(),
            )
            .join(' '),
        _ => formatDate(value, parts[1]),
      };
    });
  }

  static String letters(int index) {
    String s = '';
    var n = index + 1;
    while (n > 0) {
      n--;
      s = String.fromCharCode(97 + n % 26) + s;
      n ~/= 26;
    }
    return s;
  }

  static String formatDate(String value, String format) {
    final date =
        DateTime.tryParse(value) ??
        (double.tryParse(value) != null
            ? DateTime(
              1899,
              12,
              30,
            ).add(Duration(days: double.parse(value).floor()))
            : null);
    if (date == null) {
      return value;
    }
    try {
      return DateFormat(format).format(date);
    } catch (_) {
      return value;
    }
  }

  static Set<String> missing(String template, Iterable<String> headers) =>
      pattern
          .allMatches(template)
          .map((m) => m[1]!.split('|').first)
          .where(
            (k) =>
                !headers.contains(k) &&
                !builtIns.contains(k) &&
                !k.startsWith('#:'),
          )
          .toSet();
}

String sanitizeFilename(String value) {
  var s =
      value
          .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
          .replaceAll(RegExp(r'[. ]+$'), '')
          .trim();
  if (s.isEmpty) {
    s = 'certificate';
  }
  if (RegExp(
    r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)',
    caseSensitive: false,
  ).hasMatch(s)) {
    s = '_$s';
  }
  return s.length > 150 ? s.substring(0, 150) : s;
}

class UniqueNames {
  final Set<String> _used = {};
  String take(String raw) {
    final base = sanitizeFilename(raw);
    var value = base;
    var i = 2;
    while (!_used.add(value.toLowerCase())) {
      value = '${base}_${i++}';
    }
    return value;
  }
}
