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
    exporting.value = true;
    _cancel = false;
    result.value = null;
    try {
      final pages =
          selectedPages.isEmpty
                ? List.generate(
                  projectController.activeRows.length,
                  (index) => index,
                )
                : selectedPages.toList()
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
        title: 'Bulk Certificate Editor export',
        files: [XFile(files.last.path)],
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
