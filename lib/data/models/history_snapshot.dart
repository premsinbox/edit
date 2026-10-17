class HistorySnapshot {
  const HistorySnapshot({
    required this.createdAt,
    required this.label,
    required this.projectJson,
    required this.dataJson,
  });

  final DateTime createdAt;
  final String label;
  final Map<String, dynamic> projectJson;
  final Map<String, dynamic> dataJson;

  Map<String, dynamic> toJson() => {
    'createdAt': createdAt.toIso8601String(),
    'label': label,
    'projectJson': projectJson,
    'dataJson': dataJson,
  };
}
