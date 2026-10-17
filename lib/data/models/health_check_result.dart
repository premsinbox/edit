class HealthIssue {
  const HealthIssue({
    required this.title,
    required this.description,
    required this.severity,
    this.rowIndex,
    this.column,
    this.id,
  });

  final String title;
  final String description;
  final HealthSeverity severity;
  final int? rowIndex;
  final String? column;
  final String? id;

  String get key => id ?? '${title}_${rowIndex ?? "none"}_${column ?? "none"}';
}

enum HealthSeverity { info, warning, error }

class HealthCheckResult {
  const HealthCheckResult(this.issues);

  final List<HealthIssue> issues;

  bool get hasErrors =>
      issues.any((item) => item.severity == HealthSeverity.error);
  bool get hasWarnings => issues.isNotEmpty;
}

