import 'package:get/get.dart';

import '../../data/models/background_image_model.dart';
import '../../data/models/crop_data.dart';
import '../project/project_controller.dart';

class CropController extends GetxController {
  CropController(this.projectController);

  final ProjectController projectController;
  final applyToSelected = false.obs;
  final currentPreset = 'Free'.obs;

  static const List<String> presets = [
    'Free',
    'Original',
    'A4',
    '16:9',
    '4:3',
    '1:1',
  ];

  double? ratioForPreset(String label, {double nativeAspect = 1.414}) {
    return switch (label) {
      'Free' => null,
      'Original' => nativeAspect,
      'A4' => 1.4142,
      '16:9' => 16 / 9,
      '4:3' => 4 / 3,
      '1:1' => 1.0,
      _ => null,
    };
  }

  void applyAspect(
    BackgroundImageModel background,
    String label, {
    double nativeAspect = 1.414,
  }) {
    currentPreset.value = label;
    if (label == 'Free') {
      projectController.updateBackground(
        background.copyWith(
          crop: background.crop.copyWith(aspectLabel: 'Free'),
        ),
        applyToSelected: applyToSelected.value,
      );
      return;
    }

    final ratio = ratioForPreset(label, nativeAspect: nativeAspect) ?? 1.414;
    // Calculate centered crop in normalized 0..1 space
    // Notice: image width/height in normalized coordinates is 1.0 x 1.0.
    // In physical pixels, display ratio R = (cropW * imgW) / (cropH * imgH)
    // => (cropW / cropH) = R * (imgH / imgW) = R / nativeAspect!
    final normalizedAspect = ratio / nativeAspect;
    final crop = _centerCrop(normalizedAspect, label);
    projectController.updateBackground(
      background.copyWith(crop: crop),
      applyToSelected: applyToSelected.value,
    );
  }

  void updateCrop(BackgroundImageModel background, CropData crop) {
    projectController.updateBackground(
      background.copyWith(crop: crop),
      applyToSelected: applyToSelected.value,
    );
  }

  void shift(BackgroundImageModel background, double dx, double dy) {
    final crop = background.crop;
    final width = crop.right - crop.left;
    final height = crop.bottom - crop.top;
    final left = (crop.left + dx).clamp(0.0, 1.0 - width);
    final top = (crop.top + dy).clamp(0.0, 1.0 - height);
    updateCrop(
      background,
      crop.copyWith(
        left: left,
        top: top,
        right: left + width,
        bottom: top + height,
      ),
    );
  }

  CropData _centerCrop(double normalizedRatio, String label) {
    var width = 1.0;
    var height = 1.0;
    if (normalizedRatio > 1) {
      height = 1 / normalizedRatio;
    } else {
      width = normalizedRatio;
    }
    final left = (1.0 - width) / 2;
    final top = (1.0 - height) / 2;
    return CropData(
      left: left.clamp(0.0, 1.0),
      top: top.clamp(0.0, 1.0),
      right: (left + width).clamp(0.0, 1.0),
      bottom: (top + height).clamp(0.0, 1.0),
      aspectLabel: label,
    );
  }
}

