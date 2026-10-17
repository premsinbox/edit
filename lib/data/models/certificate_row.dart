class CertificateRow {
  const CertificateRow({
    required this.values,
    this.skipped = false,
    this.edited = false,
  });

  final Map<String, String> values;
  final bool skipped;
  final bool edited;

  Map<String, dynamic> toJson() => {
    'values': values,
    'skipped': skipped,
    'edited': edited,
  };

  factory CertificateRow.fromJson(Map<String, dynamic> json) {
    return CertificateRow(
      values: ((json['values'] as Map?) ?? {}).map(
        (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
      ),
      skipped: json['skipped'] as bool? ?? false,
      edited: json['edited'] as bool? ?? false,
    );
  }

  CertificateRow copyWith({
    Map<String, String>? values,
    bool? skipped,
    bool? edited,
  }) {
    return CertificateRow(
      values: values ?? this.values,
      skipped: skipped ?? this.skipped,
      edited: edited ?? this.edited,
    );
  }
}
