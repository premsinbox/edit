import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/system_theme.dart';
import 'data/services/app_settings.dart';
import 'features/editor/project_flow_controller.dart';
import 'routes/app_pages.dart';
import 'routes/app_routes.dart';
import 'features/dashboard/dashboard_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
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
    themeMode:
        Get.isRegistered<AppSettings>()
            ? Get.find<AppSettings>().mode.value
            : ThemeMode.system,
    builder: (_, child) => SystemTheme(child: child ?? const SizedBox.shrink()),
    initialRoute: AppRoutes.splash,
    getPages: AppPages.pages,
    routingCallback: (routing) {
      if ((routing?.current == AppRoutes.dashboard ||
              routing?.current == '/') &&
          Get.isRegistered<DashboardController>()) {
        Get.find<ProjectFlowController>().flush().then((_) {
          if (Get.isRegistered<DashboardController>()) {
            Get.find<DashboardController>().refreshProjects();
          }
        });
      }
    },
  );
}
