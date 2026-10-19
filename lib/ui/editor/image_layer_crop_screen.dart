import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../bloc/project/project_controller.dart';
import '../../data/models/background_image_model.dart';
import '../../data/models/crop_data.dart';
import '../widgets/canvas/image_crop_editor.dart';
import '../widgets/canvas/page_scope_bar.dart';

class ImageLayerCropScreen extends GetView<ProjectController> {
  const ImageLayerCropScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Crop image')),
      body: Obx(() {
        final element = controller.selectedElement;
        if (element == null) {
          return const Center(child: Text('Select an image to crop.'));
        }
        final image = controller.images[element.assetPath];
        final all = controller.scope.value == EditScope.allPages;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const PageScopeBar(cropping: true, showNavigation: false),
            const SizedBox(height: 12),
            Text(
              all
                  ? 'Changes affect this image layer on all pages.'
                  : 'Changes affect this image on page ${controller.selectedPage.value + 1} only.',
            ),
            const SizedBox(height: 16),
            ImageCropEditor(
              image: image,
              background: BackgroundImageModel(
                id: element.id,
                name: element.template,
                path: element.assetPath,
                crop: element.crop,
                flipX: element.flipX,
                flipY: element.flipY,
              ),
              onChanged:
                  (crop) => controller.updateSelected(
                    (item) => item.copyWith(crop: crop),
                  ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed:
                      () => controller.updateSelected(
                        (item) => item.copyWith(crop: const CropData()),
                      ),
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Reset crop'),
                ),
                OutlinedButton.icon(
                  onPressed: controller.applySelectedCropToAll,
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('Apply crop to all pages'),
                ),
                FilledButton.icon(
                  onPressed: () => Get.back(),
                  icon: const Icon(Icons.check),
                  label: const Text('Done'),
                ),
              ],
            ),
          ],
        );
      }),
    );
  }
}
