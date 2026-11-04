import 'package:get/get.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../../data/repositories/project_repository.dart';
import '../../data/services/app_settings.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/feedback.dart';
import '../editor/project_flow_controller.dart';

class DashboardController extends GetxController {
  final repository = Get.find<ProjectRepository>();
  final generationMode = 'certificate'.obs;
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
      final values = await repository.all();
      final used = <String>[];
      for (final p in values) {
        final name = uniqueProjectName(p.name, used);
        used.add(name);
        if (name != p.name) {
          p.name = name;
          await repository.save(p);
        }
      }
      projects.assignAll(values);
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
                (generationMode.value == 'certificate'
                    ? !p.isCodeGeneration
                    : p.isCodeGeneration) &&
                p.name.toLowerCase().contains(query.value.toLowerCase()),
          )
          .toList();
  int categoryCount(bool codes) =>
      projects
          .where((p) => p.trashed == null && p.isCodeGeneration == codes)
          .length;
  bool _creating = false, _opening = false, _restoring = false;
  final _actions = <String>{};
  Future<void> create() async {
    if (_creating || _opening) return;
    _creating = true;
    try {
      final name = await askText(
        'New project',
        initial:
            generationMode.value == 'certificate'
                ? 'Untitled certificate'
                : generationMode.value == 'qr'
                ? 'QR codes'
                : 'Barcodes',
      );
      if (name == null || name.trim().isEmpty) {
        return;
      }
      final p = Project(
        id: newId(),
        name: uniqueProjectName(
          name,
          (await repository.all()).map((p) => p.name),
        ),
      );
      p.generationMode = generationMode.value;
      if (p.isCodeGeneration) {
        final qr = p.generationMode == 'qr';
        p.codeLayout = CodeLayout(width: qr ? 40 : 60, height: qr ? 40 : 30);
        p.ratio = p.codeLayout.widthMm / p.codeLayout.heightMm;
        p.headers = ['Code'];
        p.layers = [
          LayerModel(
            id: newId(),
            type: qr ? 'qr' : 'barcode',
            text: '{Code}',
            x: 0,
            y: 0,
            w: 1,
            h: 1,
            color: 0xff000000,
            code: CodeOptions(
              enabled: true,
              kind: qr ? 'qr' : 'code128',
              margin: qr ? 4 : 10,
              label: !qr,
              rejectDuplicates: true,
            ),
          ),
        ];
      }
      await repository.save(p);
      await open(p);
    } catch (e) {
      notice('Could not create project: $e');
    } finally {
      _creating = false;
    }
  }

  Future<void> open(Project p) async {
    if (_opening) return;
    _opening = true;
    try {
      final flow = Get.find<ProjectFlowController>();
      await flow.flush();
      if (flow.hasUnsavedChanges) {
        notice(
          'Save the current project before opening another. Check free storage and try again.',
        );
        return;
      }
      final latest =
          (await repository.all()).where((v) => v.id == p.id).firstOrNull ?? p;
      flow.open(latest);
      await Get.toNamed(
        ['/images', '/data', '/editor', '/preview', '/export'][latest.step
            .clamp(0, 4)],
      );
      await flow.flush();
      await refreshProjects();
    } catch (e) {
      notice('Could not open project: $e');
    } finally {
      _opening = false;
    }
  }

  Future<void> action(Project p, String action) async {
    if (!_actions.add(p.id)) return;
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
              ..name = uniqueProjectName(
                '${p.name} copy',
                (await repository.all()).map((p) => p.name),
              )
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
    } finally {
      _actions.remove(p.id);
    }
  }

  Future<void> restoreBackup() async {
    if (_restoring) return;
    _restoring = true;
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
    } finally {
      _restoring = false;
    }
  }
}

class DashboardBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => DashboardController());
  }
}
