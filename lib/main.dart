import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/font_catalog.dart';
import 'data/database/app_database.dart';
import 'data/repositories/project_repository.dart';
import 'features/editor/project_flow_controller.dart';
import 'routes/app_pages.dart';
import 'features/dashboard/dashboard_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final root = await Directory(
      p.join((await getApplicationDocumentsDirectory()).path, 'bulk_image'),
    ).create(recursive: true);
    final database = AppDatabase(File(p.join(root.path, 'projects.sqlite')));
    Get.put(ProjectRepository(database, root), permanent: true);
    Get.put(ProjectFlowController(), permanent: true);
    await FontCatalog.load();
    runApp(const BulkImageApp());
  } catch (e) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Bulk Image could not start. Your saved files have not been removed.\n\n$e',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BulkImageApp extends StatelessWidget {
  const BulkImageApp({super.key});
  @override
  Widget build(BuildContext context) => GetMaterialApp(
    title: 'Bulk Image',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(false),
    darkTheme: AppTheme.build(true),
    themeMode: ThemeMode.system,
    initialRoute: '/',
    getPages: AppPages.pages,
    routingCallback: (routing) {
      if (routing?.current == '/' && Get.isRegistered<DashboardController>()) {
        Get.find<ProjectFlowController>().flush().then((_) {
          if (Get.isRegistered<DashboardController>()) {
            Get.find<DashboardController>().refreshProjects();
          }
        });
      }
    },
  );
}
