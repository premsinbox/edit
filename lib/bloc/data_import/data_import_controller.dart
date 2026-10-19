import 'package:get/get.dart';

import '../project/project_controller.dart';

class DataImportController extends GetxController {
  DataImportController(this.projectController);

  final ProjectController projectController;

  Future<void> pickAndPreview() => projectController.importDataFile();

  bool commit() => projectController.commitWorkbook();
}
