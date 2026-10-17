import 'crop_data.dart';

class BackgroundImageModel {
  const BackgroundImageModel({
    required this.id,
    required this.name,
    this.path,
    this.selected = true,
    this.crop = const CropData(),
    this.flipX = false,
    this.flipY = false,
    this.effect = ImageEffect.none,
  });

  final String id;
  final String name;
  final String? path;
  final bool selected;
  final CropData crop;
  final bool flipX;
  final bool flipY;
  final ImageEffect effect;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'path': path,
    'selected': selected,
    'crop': crop.toJson(),
    'flipX': flipX,
    'flipY': flipY,
    'effect': effect.name,
  };

  factory BackgroundImageModel.fromJson(Map<String, dynamic> json) {
    return BackgroundImageModel(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Background',
      path: json['path'] as String?,
      selected: json['selected'] as bool? ?? true,
      crop: CropData.fromJson(
        (json['crop'] as Map?)?.cast<String, dynamic>() ?? {},
      ),
      flipX: json['flipX'] as bool? ?? false,
      flipY: json['flipY'] as bool? ?? false,
      effect: ImageEffect.values.firstWhere(
        (item) => item.name == json['effect'],
        orElse: () => ImageEffect.none,
      ),
    );
  }

  BackgroundImageModel copyWith({
    String? name,
    String? path,
    bool? selected,
    CropData? crop,
    bool? flipX,
    bool? flipY,
    ImageEffect? effect,
  }) {
    return BackgroundImageModel(
      id: id,
      name: name ?? this.name,
      path: path ?? this.path,
      selected: selected ?? this.selected,
      crop: crop ?? this.crop,
      flipX: flipX ?? this.flipX,
      flipY: flipY ?? this.flipY,
      effect: effect ?? this.effect,
    );
  }
}

enum ImageEffect { none, grayscale, warm, cool, contrast }
