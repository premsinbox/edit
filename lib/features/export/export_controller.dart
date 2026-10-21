import 'dart:io';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';
import '../../data/services/export_service.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/feedback.dart';
import '../editor/project_flow_controller.dart';

class ExportController extends GetxController {
  final flow = Get.find<ProjectFlowController>();
  final settings = ExportSettings();
  final service = ExportService();
  final busy = false.obs, done = 0.obs, total = 0.obs, revision = 0.obs;
  final result = Rxn<ExportResult>();
  @override
  void onInit() {
    super.onInit();
    settings.selected = flow.selectedPages.isNotEmpty;
    settings.filename =
        flow.p.headers.contains('Name')
            ? '{project}_{Name}_{#}'
            : flow.p.headers.isNotEmpty
            ? '{project}_{${flow.p.headers.first}}_{#}'
            : '{project}_{#}';
  }

  void change(void Function() edit) {
    edit();
    revision.value++;
  }

  Future<void> run({bool retry = false}) async {
    if (busy.value) {
      return;
    }
    final previous = result.value;
    final snapshot = Project.fromJson(flow.p.toJson());
    final rows =
        snapshot.activeRows
            .where(
              (r) =>
                  retry
                      ? (previous?.failed.containsKey(r.id) ?? false)
                      : !settings.selected || flow.selectedPages.contains(r.id),
            )
            .toList();
    if (rows.isEmpty) {
      notice('Select at least one recipient');
      return;
    }
    busy.value = true;
    flow.exporting.value = true;
    flow.exportDone.value = 0;
    flow.exportTotal.value = rows.length;
    flow.cancelExport = () => service.cancelled = true;
    done.value = 0;
    total.value = rows.length;
    try {
      await flow.flush();
      result.value = await service.run(
        snapshot,
        rows,
        settings,
        flow.repository.root,
        (n, t) {
          done.value = n;
          flow.exportDone.value = n;
          total.value = t;
          flow.exportTotal.value = t;
        },
      );
      if (retry && previous != null && result.value != null) {
        final current = result.value!;
        result.value = ExportResult(
          [...previous.files, ...current.files],
          current.failed,
          current.directory,
          cancelled: current.cancelled,
          warning: current.warning,
        );
      }
    } catch (e) {
      notice('Export failed: $e');
    } finally {
      busy.value = false;
      flow.exporting.value = false;
      flow.cancelExport = null;
    }
  }

  Future<void> share() async {
    final files = result.value?.files ?? [];
    if (files.isEmpty) {
      return;
    }
    try {
      await SharePlus.instance.share(
        ShareParams(files: files.map(XFile.new).toList()),
      );
    } catch (e) {
      notice('Could not share: $e');
    }
  }

  Future<void> printPdf() async {
    final files =
        result.value?.files.where((p) => p.endsWith('.pdf')).toList() ?? [];
    if (files.isEmpty) {
      notice('Turn ZIP off and export PDF to print');
      return;
    }
    await Printing.layoutPdf(onLayout: (_) => File(files.first).readAsBytes());
  }

  @override
  void onClose() {
    service.cancelled = true;
    super.onClose();
  }
}

class ExportBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => ExportController());
  }
}
