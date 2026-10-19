import 'package:get/get.dart';

import '../../data/models/certificate_project.dart';
import '../../data/repositories/project_repository.dart';
import '../crop/crop_controller.dart';
import '../data_import/data_import_controller.dart';
import '../export/export_controller.dart';
import '../project/project_controller.dart';

enum DashboardTab { projects, trash }

class DashboardController extends GetxController {
  DashboardController(this.repository);

  final ProjectRepository repository;
  final projects = <CertificateProject>[].obs;
  final query = ''.obs;
  final tab = DashboardTab.projects.obs;
  final loading = false.obs;

  List<CertificateProject> get visibleProjects {
    final text = query.value.trim().toLowerCase();
    return projects.where((project) {
      final inTab = switch (tab.value) {
        DashboardTab.projects => project.trashedAt == null,
        DashboardTab.trash => project.trashedAt != null,
      };
      return inTab &&
          (text.isEmpty || project.name.toLowerCase().contains(text));
    }).toList();
  }

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    loading.value = true;
    try {
      projects.assignAll(await repository.listProjects());
      if (projects.isEmpty) {
        final sample = await repository.createSampleProject();
        projects.assignAll([sample]);
      }
    } finally {
      loading.value = false;
    }
  }

  Future<void> createProject() async {
    final project = CertificateProject.empty();
    await repository.saveProject(project);
    projects.insert(0, project);
    openProject(project, initialStep: ProjectStep.images);
  }

  void openProject(CertificateProject project, {ProjectStep? initialStep}) {
    if (Get.isRegistered<CropController>()) {
      Get.delete<CropController>();
    }
    if (Get.isRegistered<DataImportController>()) {
      Get.delete<DataImportController>();
    }
    if (Get.isRegistered<ExportController>()) {
      Get.delete<ExportController>();
    }
    if (Get.isRegistered<ProjectController>()) {
      Get.delete<ProjectController>();
    }
    Get.put(
      ProjectController(
        repository: repository,
        initialProject: project,
        initialStep: initialStep,
      ),
    );
    Get.toNamed('/project');
  }

  Future<void> duplicateProject(CertificateProject project) async {
    final copy = project.copyWith(
      name: '${project.name} copy',
      updatedAt: DateTime.now(),
      clearTrash: true,
    );
    final duplicated = CertificateProject(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: copy.name,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      backgrounds: copy.backgrounds,
      rows: copy.rows,
      masterElements: copy.masterElements,
      pageOverrides: copy.pageOverrides,
      pageBackgroundOverrides: copy.pageBackgroundOverrides,
      pageSize: copy.pageSize,
      pairingMode: copy.pairingMode,
      pairingColumn: copy.pairingColumn,
      isTemplate: copy.isTemplate,
    );
    await repository.saveProject(duplicated);
    await load();
  }

  Future<void> moveToTrash(CertificateProject project) async {
    await repository.saveProject(project.copyWith(trashedAt: DateTime.now()));
    await load();
  }

  Future<void> restore(CertificateProject project) async {
    await repository.saveProject(project.copyWith(clearTrash: true));
    await load();
  }

  Future<void> saveAsTemplate(CertificateProject project) async {
    await repository.saveProject(project.copyWith(isTemplate: true));
    await load();
  }
}
