import 'dart:io';
import 'dart:ui' as ui;
import 'package:get/get.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/feedback.dart';
import '../editor/project_flow_controller.dart';

class CropController extends GetxController {
  final flow = Get.find<ProjectFlowController>();
  final selected = 0.obs,
      applyAll = true.obs,
      busy = false.obs,
      ratio = 'Free'.obs;
  BackgroundAsset? get image =>
      flow.p.images.isEmpty
          ? null
          : flow.p.images[selected.value.clamp(0, flow.p.images.length - 1)];
  Future<void> pick(String source) async {
    try {
      busy.value = true;
      List<String> paths = [];
      if (source == 'files') {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.image,
          allowMultiple: true,
        );
        paths = result?.paths.whereType<String>().toList() ?? [];
      } else if (source == 'camera') {
        final result = await ImagePicker().pickImage(
          source: ImageSource.camera,
        );
        if (result != null) {
          paths = [result.path];
        }
      } else {
        paths =
            (await ImagePicker().pickMultiImage()).map((e) => e.path).toList();
      }
      final images = <BackgroundAsset>[];
      for (final path in paths) {
        final copied = await flow.repository.importAsset(path);
        final codec = await ui.instantiateImageCodec(
          await File(copied).readAsBytes(),
          targetWidth: 200,
        );
        final frame =
            await codec
                .getNextFrame(); // Read original dimensions without keeping the full decoded image.
        final descriptor = await ui.ImageDescriptor.encoded(
          await ui.ImmutableBuffer.fromFilePath(copied),
        );
        images.add(
          BackgroundAsset(
            id: '${newId()}_${images.length}',
            path: copied,
            name: path.split('/').last,
            width: descriptor.width.toDouble(),
            height: descriptor.height.toDouble(),
          ),
        );
        descriptor.dispose();
        frame.image.dispose();
        codec.dispose();
      }
      if (images.isNotEmpty) {
        flow.change(() {
          if (flow.p.images.isEmpty) {
            flow.p.ratio = images.first.width / images.first.height;
          }
          flow.p.images.addAll(images);
        });
        selected.value = flow.p.images.length - images.length;
      }
    } catch (e) {
      notice('Could not add image: $e');
    } finally {
      busy.value = false;
    }
  }

  void setCrop(List<double> rect, {bool history = true}) {
    if (image == null) {
      return;
    }
    flow.change(() {
      for (final item in applyAll.value ? flow.p.images : [image!]) {
        item.crop = List.of(rect);
      }
      flow.p.ratio = image!.width * rect[2] / (image!.height * rect[3]);
    }, history: history);
  }

  void setRatio(String value) {
    ratio.value = value;
    if (image == null) {
      return;
    }
    final target = switch (value) {
      '16:9' => 16 / 9,
      '4:3' => 4 / 3,
      '1:1' => 1.0,
      'Landscape' => 1.414,
      'Portrait' => 1 / 1.414,
      _ => image!.width / image!.height,
    };
    final original = image!.width / image!.height;
    double w = 1, h = 1;
    if (original > target) {
      w = target / original;
    } else {
      h = original / target;
    }
    setCrop([(1 - w) / 2, (1 - h) / 2, w, h]);
  }
}

class CropBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => CropController());
  }
}
