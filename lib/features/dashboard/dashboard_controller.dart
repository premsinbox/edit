import 'package:get/get.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../../data/repositories/project_repository.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/feedback.dart';
import '../editor/project_flow_controller.dart';

class DashboardController extends GetxController {
  final repository = Get.find<ProjectRepository>();
  final projects = <Project>[].obs,
      query = ''.obs,
      trash = false.obs,
      loading = true.obs;
  @override
  void onInit() {
    super.onInit();
    refreshProjects();
  }

  Future<void> refreshProjects() async {
    try {
      projects.assignAll(await repository.all());
    } catch (e) {
      notice('Could not read projects: $e');
    } finally {
      loading.value = false;
    }
  }

  List<Project> get filtered =>
      projects
          .where(
            (p) =>
                (p.trashed != null) == trash.value &&
                p.name.toLowerCase().contains(query.value.toLowerCase()),
          )
          .toList();
  Future<void> create() async {
    final name = await askText('New project', initial: 'Untitled certificate');
    if (name == null || name.trim().isEmpty) {
      return;
    }
    final p = Project(id: newId(), name: name.trim());
    await repository.save(p);
    open(p);
  }

  Future<void> open(Project p) async {
    final flow = Get.find<ProjectFlowController>();
    await flow.flush();
    final latest =
        (await repository.all()).where((v) => v.id == p.id).firstOrNull ?? p;
    flow.open(latest);
    await Get.toNamed(
      ['/images', '/data', '/editor', '/preview', '/export'][latest.step],
    );
    await flow.flush();
    await refreshProjects();
  }

  Future<void> action(Project p, String action) async {
    try {
      if (action == 'backup') {
        final file = await repository.backup(p);
        await SharePlus.instance.share(ShareParams(files: [XFile(file)]));
        return;
      }
      if (action == 'duplicate') {
        final copy =
            Project.fromJson(p.toJson())
              ..id = newId()
              ..name = '${p.name} copy'
              ..edited = DateTime.now()
              ..trashed = null;
        await repository.save(copy);
      } else {
        p.trashed = action == 'restore' ? null : DateTime.now();
        await repository.save(p);
      }
      await refreshProjects();
    } catch (e) {
      notice('Project action failed: $e');
    }
  }

  Future<void> restoreBackup() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );
      if (result?.files.single.path == null) {
        return;
      }
      await repository.restore(result!.files.single.path!);
      await refreshProjects();
      notice('Backup restored');
    } catch (e) {
      notice('Could not restore backup: $e');
    }
  }
}

class DashboardBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => DashboardController());
  }
}
