import 'dart:ui' as ui;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import '../../domain/entities/project.dart';
import '../../domain/entities/element_geometry.dart';
import '../../core/utils/feedback.dart';
import '../../core/widgets/app_sheet.dart';
import '../editor/project_flow_controller.dart';

class CropController extends GetxController {
  final flow = Get.find<ProjectFlowController>();
  final selected = 0.obs,
      applyAll = true.obs,
      busy = false.obs,
      ratio = 'Original'.obs,
      selecting = false.obs;
  final marked = <String>{}.obs;
  final transform = TransformationController();
  @override
  void onInit() {
    super.onInit();
    ratio.value = image?.cropMode ?? 'Original';
  }

  BackgroundAsset? get image =>
      flow.p.images.isEmpty
          ? null
          : flow.p.images[selected.value.clamp(0, flow.p.images.length - 1)];
  double? get fixedRatio => switch (ratio.value) {
    'Original' => image == null ? null : image!.width / image!.height,
    '16:9' => 16 / 9,
    '4:3' => 4 / 3,
    '1:1' => 1.0,
    '4:5' => 4 / 5,
    '9:16' => 9 / 16,
    'Landscape' => 1.41421356,
    'Portrait' => 1 / 1.41421356,
    _ => null,
  };
  Future<void> addSources() async {
    if (busy.value || isClosed) return;
    final project = flow.p;
    final source = await chooseOption('Add images', {
      'gallery': 'Gallery',
      'camera': 'Camera',
      'files': 'Files',
    });
    if (source != null && !isClosed && identical(flow.project.value, project)) {
      await pick(source);
    }
  }

  Future<void> pick(String source) async {
    if (busy.value) {
      return;
    }
    busy.value = true;
    final project = flow.p;
    final imported = <String>[];
    bool current() => !isClosed && identical(flow.project.value, project);
    try {
      List<String> paths = [];
      // Native picker/camera permissions are requested only by these tap actions.
      // Android Photo Picker grants scoped access to chosen images, without a
      // broad library/storage permission request.
      if (source == 'files') {
        paths =
            (await FilePicker.platform.pickFiles(
              type: FileType.image,
              allowMultiple: true,
            ))?.paths.whereType<String>().toList() ??
            [];
      } else if (source == 'camera') {
        final result = await ImagePicker().pickImage(
          source: ImageSource.camera,
        );
        if (result != null) {
          paths = [result.path];
        }
      } else {
        paths =
            (await ImagePicker().pickMultiImage()).map((f) => f.path).toList();
      }
      if (!current()) return;
      final values = <BackgroundAsset>[];
      for (final path in paths) {
        if (!current()) return;
        final copied = await flow.repository.importAsset(path);
        imported.add(copied);
        final buffer = await ui.ImmutableBuffer.fromFilePath(copied);
        ui.ImageDescriptor? descriptor;
        try {
          descriptor = await ui.ImageDescriptor.encoded(buffer);
          values.add(
            BackgroundAsset(
              id: '${newId()}_${values.length}',
              path: copied,
              name: path.split('/').last,
              width: descriptor.width.toDouble(),
              height: descriptor.height.toDouble(),
            ),
          );
        } finally {
          descriptor?.dispose();
          buffer.dispose();
        }
      }
      if (current() && values.isNotEmpty) {
        appendImages(values);
        imported.clear();
      }
    } on PlatformException catch (e) {
      notice(
        e.code.contains('denied')
            ? 'Access was not granted. Tap Gallery or Camera to try again, or allow access in device settings.'
            : 'Could not open $source: ${e.message ?? e.code}',
      );
    } catch (e) {
      notice('Could not add image: $e');
    } finally {
      for (final path in imported) {
        try {
          await File(path).delete();
        } on FileSystemException {
          /* Uncommitted import cleanup. */
        }
      }
      busy.value = false;
    }
  }

  void appendImages(List<BackgroundAsset> values) {
    if (values.isEmpty) return;
    final first = flow.p.images.isEmpty;
    final index = flow.p.images.length;
    flow.change(() {
      flow.p.images.addAll(values);
      if (first) flow.p.ratio = values.first.width / values.first.height;
    });
    selected.value = index;
    ratio.value = image?.cropMode ?? 'Original';
    transform.value = Matrix4.identity();
  }

  void selectImage(int i) {
    if (i < 0 || i >= flow.p.images.length) return;
    if (selecting.value) {
      final id = flow.p.images[i].id;
      if (!marked.add(id)) {
        marked.remove(id);
      }
      return;
    }
    selected.value = i;
    ratio.value = image?.cropMode ?? 'Original';
    transform.value = Matrix4.identity();
  }

  void setCrop(List<double> value, {bool history = true}) {
    if (image == null) {
      return;
    }
    final current = image!;
    flow.change(() {
      for (final item in applyAll.value ? flow.p.images : [current]) {
        item.crop =
            item.id == current.id || fixedRatio == null
                ? List.of(value)
                : ratio.value == 'Original'
                ? [0, 0, 1, 1]
                : ImageCropGeometry.cover(
                  value,
                  item.width / item.height,
                  fixedRatio!,
                );
        item.cropMode = ratio.value;
      }
      flow.p.ratio = current.width * value[2] / (current.height * value[3]);
    }, history: history);
  }

  void setRatio(String value) {
    ratio.value = value;
    if (image == null) {
      return;
    }
    final target = fixedRatio;
    if (target == null) {
      flow.change(() {
        for (final item in applyAll.value ? flow.p.images : [image!]) {
          item.cropMode = value;
        }
      });
      return;
    }
    final rect = ImageCropGeometry.cover(
      [0, 0, 1, 1],
      image!.width / image!.height,
      target,
    );
    setCrop(rect);
    if (value == 'Original') {
      transform.value = Matrix4.identity();
    }
  }

  List<double> resize(
    List<double> original,
    ElementHandle handle,
    Offset delta,
    Size display,
  ) {
    final layer = LayerModel(
      id: 'crop',
      type: 'image',
      x: original[0],
      y: original[1],
      w: original[2],
      h: original[3],
      preserveAspect: fixedRatio != null,
    );
    final result = ElementGeometry.resize(layer, handle, delta, display);
    var rect = [result.x, result.y, result.w, result.h];
    final target = fixedRatio;
    if (target != null) {
      rect = ImageCropGeometry.cover(
        ImageCropGeometry.constrain(rect),
        image!.width / image!.height,
        target,
      );
    }
    return ImageCropGeometry.constrain(rect);
  }

  void reorder(int oldIndex, int newIndex) {
    final id = image?.id;
    flow.change(() {
      if (newIndex > oldIndex) {
        newIndex--;
      }
      final item = flow.p.images.removeAt(oldIndex);
      flow.p.images.insert(newIndex, item);
    });
    selected.value = flow.p.images
        .indexWhere((i) => i.id == id)
        .clamp(0, flow.p.images.length - 1);
  }

  Future<void> removeSelected() async {
    if (marked.isEmpty) {
      return;
    }
    final project = flow.p, currentId = image?.id;
    final ids = marked.toSet();
    final confirmed = await showAppSheet<bool>(
      'Remove ${marked.length} images?',
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Only the selected images will be removed from this project.',
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Remove images'),
          ),
        ],
      ),
    );
    if (confirmed != true ||
        isClosed ||
        !identical(flow.project.value, project)) {
      return;
    }
    flow.change(() => flow.p.images.removeWhere((i) => ids.contains(i.id)));
    marked.clear();
    selecting.value = false;
    selected.value =
        flow.p.images.isEmpty
            ? 0
            : flow.p.images
                .indexWhere((image) => image.id == currentId)
                .clamp(0, flow.p.images.length - 1);
    ratio.value = image?.cropMode ?? 'Original';
    transform.value = Matrix4.identity();
  }

  @override
  void onClose() {
    transform.dispose();
    super.onClose();
  }
}

class CropBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => CropController());
  }
}
