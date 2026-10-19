import 'dart:io';

import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/models/export_options.dart';
import '../../render/export_engine.dart';
import '../project/project_controller.dart';

class ExportController extends GetxController {
  ExportController(this.projectController);

  final ProjectController projectController;
  final options = const ExportOptions().obs;
  final selectedPages = <int>{}.obs;
  final exporting = false.obs;
  final progress = const ExportProgress(0, 0).obs;
  final result = Rxn<ExportResult>();
  var _cancel = false;

  void updateOptions(ExportOptions next) {
    options.value = next;
  }

  void togglePage(int page, bool selected) {
    if (selected) {
      selectedPages.add(page);
    } else {
      selectedPages.remove(page);
    }
  }

  Future<void> export() async {
    if (exporting.value) return;
    exporting.value = true;
    _cancel = false;
    result.value = null;
    try {
      if (projectController.healthCheck().hasErrors) {
        throw StateError(
          'Resolve missing variable columns in Data before generating images.',
        );
      }
      await projectController.reloadImages();
      final total = projectController.activeRows.length;
      progress.value = ExportProgress(0, total);
      final pages =
          selectedPages.isEmpty
                ? List.generate(
                  projectController.activeRows.length,
                  (index) => index,
                )
                : selectedPages
                    .where((page) => page >= 0 && page < total)
                    .toList()
            ..sort();
      final engine = ExportEngine(
        project: projectController.value,
        images: projectController.images,
      );
      result.value = await engine.export(
        options: options.value,
        pageIndexes: pages,
        onProgress: (value) => progress.value = value,
        shouldCancel: () => _cancel,
      );
    } catch (error) {
      result.value = ExportResult(
        createdFiles: const [],
        failures: ['Export failed: $error'],
      );
    } finally {
      exporting.value = false;
    }
  }

  void cancel() {
    _cancel = true;
  }

  Future<void> shareFirst() async {
    final files = result.value?.createdFiles;
    if (files == null || files.isEmpty) {
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        title: 'Bulk Image export',
        files:
            files.last.path.endsWith('.zip')
                ? [XFile(files.last.path)]
                : files.map((file) => XFile(file.path)).toList(),
      ),
    );
  }

  String outputSummary() {
    final files = result.value?.createdFiles ?? const <File>[];
    if (files.isEmpty) {
      return 'No files exported yet.';
    }
    return files.map((file) => file.path).join('\n');
  }
}
