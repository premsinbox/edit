import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../bloc/crop/crop_controller.dart';
import '../../../bloc/project/project_controller.dart';
import '../../../data/models/background_image_model.dart';
import '../../../data/models/certificate_project.dart';
import '../../../data/models/crop_data.dart';
import '../../widgets/canvas/image_crop_editor.dart';
import '../../widgets/canvas/page_scope_bar.dart';
import '../../../render/certificate_painter.dart';

enum _MasterTool { images, crop, adjust, pages }

class BackgroundsStep extends StatefulWidget {
  const BackgroundsStep({super.key});

  @override
  State<BackgroundsStep> createState() => _BackgroundsStepState();
}

class _BackgroundsStepState extends State<BackgroundsStep> {
  _MasterTool? _tool;
  ProjectController get controller => Get.find<ProjectController>();

  @override
  Widget build(BuildContext context) {
    final crop = Get.find<CropController>();
    return Obx(() {
      final project = controller.value;
      final pageOnly =
          controller.scope.value == EditScope.thisPageOnly &&
          controller.hasData;
      final current =
          pageOnly
              ? controller.backgroundForSelectedPage
              : project.backgrounds.firstWhereOrNull(
                    (item) => item.id == controller.activeBackgroundId.value,
                  ) ??
                  project.backgrounds.firstOrNull;
      final image =
          current?.path == null ? null : controller.images[current!.path!];
      final loading = controller.addingImage.value;
      return LayoutBuilder(
        builder: (context, constraints) {
          final panelHeight = (constraints.maxHeight * .35).clamp(80.0, 240.0);
          return Column(
            children: [
              Expanded(
                child:
                    current == null
                        ? Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 96,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Start with your master image',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'One design. A new image for every data row.',
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  onPressed:
                                      loading
                                          ? null
                                          : controller.uploadBackgrounds,
                                  icon: const Icon(Icons.add, size: 40),
                                  label: Text(
                                    loading
                                        ? 'Reading image…'
                                        : 'Add master image',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        : Padding(
                          padding: const EdgeInsets.all(8),
                          child: ImageCropEditor(
                            height: double.infinity,
                            background: current,
                            image: image,
                            aspectRatio: crop.ratioForPreset(
                              current.crop.aspectLabel,
                              nativeAspect:
                                  image == null
                                      ? 1.414
                                      : image.width / image.height,
                            ),
                            onGestureStart: controller.beginCanvasGesture,
                            onGestureEnd: controller.endCanvasGesture,
                            onChanged:
                                (updated) => crop.updateCrop(current, updated),
                          ),
                        ),
              ),
              if (_tool != null)
                Container(
                  constraints: BoxConstraints(maxHeight: panelHeight),
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: _panel(current),
                  ),
                ),
              Material(
                elevation: 8,
                child: SizedBox(
                  height: 88,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final item in const [
                          (
                            _MasterTool.images,
                            Icons.add_photo_alternate_outlined,
                            'Images',
                          ),
                          (_MasterTool.crop, Icons.crop, 'Crop'),
                          (_MasterTool.adjust, Icons.tune, 'Adjust'),
                          (
                            _MasterTool.pages,
                            Icons.auto_stories_outlined,
                            'Pages',
                          ),
                        ])
                          SizedBox(
                            width: 88,
                            child: InkWell(
                              onTap:
                                  () => setState(
                                    () =>
                                        _tool =
                                            _tool == item.$1 ? null : item.$1,
                                  ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    item.$2,
                                    size: 40,
                                    color:
                                        _tool == item.$1
                                            ? Theme.of(
                                              context,
                                            ).colorScheme.primary
                                            : null,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(item.$3, maxLines: 1),
                                ],
                              ),
                            ),
                          ),
                        SizedBox(
                          width: 88,
                          child: InkWell(
                            onTap: () => controller.setStep(ProjectStep.data),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.arrow_forward, size: 40),
                                SizedBox(height: 4),
                                Text('Add data', maxLines: 1, overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    });
  }

  Widget _panel(BackgroundImageModel? current) {
    final crop = Get.find<CropController>();
    final project = controller.value;
    switch (_tool) {
      case _MasterTool.images:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilledButton.icon(
              onPressed:
                  controller.addingImage.value
                      ? null
                      : controller.uploadBackgrounds,
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 36),
              label: const Text('Add image'),
            ),
            if (project.backgrounds.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 106,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: project.backgrounds.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder:
                      (_, index) => _BackgroundThumb(
                        background: project.backgrounds[index],
                        isCurrent: current?.id == project.backgrounds[index].id,
                      ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<BackgroundPairingMode>(
                initialValue: project.pairingMode,
                decoration: const InputDecoration(labelText: 'Image pairing'),
                items: const [
                  DropdownMenuItem(
                    value: BackgroundPairingMode.oneForAll,
                    child: Text('Master image for every page'),
                  ),
                  DropdownMenuItem(
                    value: BackgroundPairingMode.orderRepeating,
                    child: Text('Repeat images in order'),
                  ),
                  DropdownMenuItem(
                    value: BackgroundPairingMode.byColumn,
                    child: Text('Match by data column'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) controller.setPairingMode(value);
                },
              ),
              if (project.pairingMode == BackgroundPairingMode.byColumn)
                DropdownButtonFormField<String>(
                  initialValue:
                      controller.headers.contains(project.pairingColumn)
                          ? project.pairingColumn
                          : null,
                  decoration: const InputDecoration(
                    labelText: 'Image name column',
                  ),
                  items: [
                    for (final header in controller.headers)
                      DropdownMenuItem(value: header, child: Text(header)),
                  ],
                  onChanged: (value) {
                    if (value != null) controller.setPairingColumn(value);
                  },
                ),
            ],
          ],
        );
      case _MasterTool.crop:
        if (current == null) return const Text('Add your master image first.');
        final image =
            current.path == null ? null : controller.images[current.path!];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Drag a side to crop one edge. Drag a corner to change width and height.',
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final label in CropController.presets)
                  ChoiceChip(
                    label: Text(label),
                    selected: current.crop.aspectLabel == label,
                    onSelected:
                        (_) => crop.applyAspect(
                          current,
                          label,
                          nativeAspect:
                              image == null
                                  ? 1.414
                                  : image.width / image.height,
                        ),
                  ),
                ActionChip(
                  label: const Text('Reset crop'),
                  onPressed:
                      () => controller.updateBackground(
                        current.copyWith(crop: const CropData()),
                      ),
                ),
              ],
            ),
            TextButton.icon(
              onPressed: () => controller.applyBackgroundToAll(current),
              icon: const Icon(Icons.copy_all),
              label: const Text('Apply crop to all pages'),
            ),
          ],
        );
      case _MasterTool.adjust:
        return current == null
            ? const Text('Add your master image first.')
            : _CropControls(background: current);
      case _MasterTool.pages:
        return Column(
          children: [
            if (controller.hasData)
              const PageScopeBar(cropping: true)
            else
              const Text(
                'Add data rows to create pages. Crop applies to the master image.',
              ),
            if (current != null)
              TextButton.icon(
                onPressed: () => controller.applyBackgroundToAll(current),
                icon: const Icon(Icons.copy_all),
                label: const Text('Apply crop to all pages'),
              ),
            if (project.pageBackgroundOverrides.containsKey(
              controller.selectedPage.value,
            ))
              TextButton.icon(
                onPressed: controller.resetPageBackground,
                icon: const Icon(Icons.restart_alt),
                label: const Text('Reset this page to master'),
              ),
          ],
        );
      case null:
        return const SizedBox.shrink();
    }
  }
}

class _BackgroundThumb extends GetView<ProjectController> {
  const _BackgroundThumb({required this.background, required this.isCurrent});

  final BackgroundImageModel background;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 124,
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color:
                isCurrent
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.outlineVariant,
            width: isCurrent ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            // Selecting/activating this background for editor
            controller.selectBackground(background.id);
          },
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: CustomPaint(
                    painter: CertificatePainter(
                      project: controller.value.copyWith(
                        backgrounds: [background.copyWith(selected: true)],
                        pageBackgroundOverrides: const {},
                      ),
                      pageIndex: 0,
                      images: controller.images,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 4,
                top: 4,
                child: Checkbox(
                  value: background.selected,
                  onChanged: (value) {
                    controller.toggleBackground(background.id, value ?? false);
                  },
                ),
              ),
              Positioned(
                right: 4,
                top: 4,
                child: IconButton(
                  iconSize: 18,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  tooltip: 'Delete background',
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () => controller.deleteBackground(background.id),
                ),
              ),
              Positioned(
                left: 8,
                right: 8,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: .6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    background.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CropControls extends StatelessWidget {
  const _CropControls({required this.background});

  final BackgroundImageModel background;

  @override
  Widget build(BuildContext context) {
    final crop = Get.find<CropController>();
    final project = Get.find<ProjectController>();
    final image =
        background.path == null ? null : project.images[background.path!];
    final nativeAspect = image == null ? 1.414 : (image.width / image.height);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Crop & Image Tools',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              'Aspect Presets',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final label in CropController.presets)
                  ChoiceChip(
                    label: Text(label),
                    selected: background.crop.aspectLabel == label,
                    onSelected: (_) {
                      crop.applyAspect(
                        background,
                        label,
                        nativeAspect: nativeAspect,
                      );
                    },
                  ),
              ],
            ),
            const Divider(height: 24),
            Text(
              'Orientation & Flip',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    project.updateBackground(
                      background.copyWith(flipX: !background.flipX),
                    );
                  },
                  icon: const Icon(Icons.flip),
                  label: const Text('Flip Horizontal'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    project.updateBackground(
                      background.copyWith(flipY: !background.flipY),
                    );
                  },
                  icon: const Icon(Icons.flip_camera_android),
                  label: const Text('Flip Vertical'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<ImageEffect>(
              key: ValueKey('${background.id}_${background.effect.name}'),
              initialValue: background.effect,
              decoration: const InputDecoration(
                labelText: 'Visual Effect',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                for (final effect in ImageEffect.values)
                  DropdownMenuItem(
                    value: effect,
                    child: Text(effect.name.capitalizeFirst ?? effect.name),
                  ),
              ],
              onChanged: (value) {
                if (value != null) {
                  project.updateBackground(background.copyWith(effect: value));
                }
              },
            ),
            const SizedBox(height: 14),
            Text(
              'Nudge Crop Window',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton.outlined(
                  tooltip: 'Nudge Left',
                  onPressed: () => crop.shift(background, -.02, 0),
                  icon: const Icon(Icons.arrow_back),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Nudge Right',
                  onPressed: () => crop.shift(background, .02, 0),
                  icon: const Icon(Icons.arrow_forward),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Nudge Up',
                  onPressed: () => crop.shift(background, 0, -.02),
                  icon: const Icon(Icons.arrow_upward),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Nudge Down',
                  onPressed: () => crop.shift(background, 0, .02),
                  icon: const Icon(Icons.arrow_downward),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
