import 'package:get/get.dart';
import '../editor/project_flow_controller.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/variables.dart';

class PreviewController extends GetxController {
  final flow = Get.find<ProjectFlowController>();
  final query = ''.obs, filter = 'All'.obs;
  bool warning(Recipient r) =>
      flow.p.headers.any((h) => (r.cells[h] ?? '').isEmpty) ||
      flow.p.layers.any(
        (l) => Variables.missing(l.text, flow.p.headers).isNotEmpty,
      );
  List<Recipient> get rows =>
      flow.p.activeRows
          .where(
            (r) =>
                r.cells.values
                    .join(' ')
                    .toLowerCase()
                    .contains(query.value.toLowerCase()) &&
                (filter.value == 'All' ||
                    filter.value == 'Edited' &&
                        flow.p.overrides[r.id]?.isNotEmpty == true ||
                    filter.value == 'Warnings' && warning(r)),
          )
          .toList();
  void open(Recipient? row) {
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
