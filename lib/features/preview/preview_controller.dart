import 'package:get/get.dart';
import '../editor/project_flow_controller.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/variables.dart';
import '../../core/utils/output_names.dart';
import '../../data/services/code_service.dart';
import '../ads/ads_service.dart';

class PreviewController extends GetxController {
  final flow = Get.find<ProjectFlowController>();
  final query = ''.obs, filter = 'All'.obs;
  void toggle(Recipient row) {
    if (!flow.p.activeRows.any((item) => item.id == row.id)) return;
    if (!flow.selectedPages.add(row.id)) flow.selectedPages.remove(row.id);
    if (Get.isRegistered<AdsService>()) {
      Get.find<AdsService>().showFeatureAd();
    }
  }

  int _codeRevision = -1;
  Map<String, List<String>> _codeErrors = {};
  Map<String, List<String>> get codeErrors {
    if (_codeRevision != flow.revision.value) {
      _codeRevision = flow.revision.value;
      _codeErrors = CodeService.validate(flow.p);
    }
    return _codeErrors;
  }

  bool warning(Recipient r) =>
      codeErrors.containsKey(r.id) ||
      flow.p.headers.any((h) => (r.cells[h] ?? '').trim().isEmpty) ||
      flow.p
          .layersFor(r.id)
          .any((l) => Variables.missing(l.text, flow.p.headers).isNotEmpty);
  List<Recipient> get rows {
    final names = OutputNames.all(flow.p);
    return flow.p.activeRows
        .where(
          (r) =>
              '${r.cells.values.join(' ')} ${names[r.id]}'
                  .toLowerCase()
                  .contains(query.value.toLowerCase()) &&
              (filter.value == 'All' ||
                  filter.value == 'Edited' &&
                      flow.p.overrides[r.id]?.isNotEmpty == true ||
                  filter.value == 'Warnings' && warning(r)),
        )
        .toList();
  }

  void open(Recipient? row) {
    if (row != null && !flow.p.activeRows.any((item) => item.id == row.id)) {
      return;
    }
    flow.pageOnly.value = row != null;
    if (row == null) {
      flow.page.value = 0;
    }
    if (row != null) {
      flow.page.value = flow.p.activeRows.indexWhere((r) => r.id == row.id);
    }
    flow.go(2);
  }

  void reset(Recipient row) =>
      flow.change(() => flow.p.overrides.remove(row.id));
}

class PreviewBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => PreviewController());
  }
}
