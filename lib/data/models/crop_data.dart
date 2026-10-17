class CropData {
  const CropData({
    this.left = 0,
    this.top = 0,
    this.right = 1,
    this.bottom = 1,
    this.aspectLabel = 'Original',
  });

  final double left;
  final double top;
  final double right;
  final double bottom;
  final String aspectLabel;

  Map<String, dynamic> toJson() => {
    'left': left,
    'top': top,
    'right': right,
    'bottom': bottom,
    'aspectLabel': aspectLabel,
  };

  factory CropData.fromJson(Map<String, dynamic> json) => CropData(
    left: (json['left'] as num?)?.toDouble() ?? 0,
    top: (json['top'] as num?)?.toDouble() ?? 0,
    right: (json['right'] as num?)?.toDouble() ?? 1,
    bottom: (json['bottom'] as num?)?.toDouble() ?? 1,
    aspectLabel: json['aspectLabel'] as String? ?? 'Original',
  );

  CropData copyWith({
    double? left,
    double? top,
    double? right,
    double? bottom,
    String? aspectLabel,
  }) {
    return CropData(
      left: left ?? this.left,
      top: top ?? this.top,
      right: right ?? this.right,
      bottom: bottom ?? this.bottom,
      aspectLabel: aspectLabel ?? this.aspectLabel,
    );
  }
}
