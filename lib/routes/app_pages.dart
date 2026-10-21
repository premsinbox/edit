import 'package:get/get.dart';
import '../features/dashboard/dashboard_controller.dart';
import '../features/dashboard/dashboard_view.dart';
import '../features/crop/crop_controller.dart';
import '../features/crop/crop_view.dart';
import '../features/data_sheet/data_sheet_controller.dart';
import '../features/data_sheet/data_sheet_view.dart';
import '../features/editor/editor_controller.dart';
import '../features/editor/editor_view.dart';
import '../features/preview/preview_controller.dart';
import '../features/preview/preview_view.dart';
import '../features/export/export_controller.dart';
import '../features/export/export_view.dart';

class AppPages {
  static final pages = [
    GetPage(
      name: '/',
      page: () => const DashboardView(),
      binding: DashboardBinding(),
    ),
    GetPage(
      name: '/images',
      page: () => const CropView(),
      binding: CropBinding(),
    ),
    GetPage(
      name: '/data',
      page: () => const DataSheetView(),
      binding: DataSheetBinding(),
    ),
    GetPage(
      name: '/editor',
      page: () => const EditorView(),
      binding: EditorBinding(),
    ),
    GetPage(
      name: '/preview',
      page: () => const PreviewView(),
      binding: PreviewBinding(),
    ),
    GetPage(
      name: '/export',
      page: () => const ExportView(),
      binding: ExportBinding(),
    ),
  ];
}
