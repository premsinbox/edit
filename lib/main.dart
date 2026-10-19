import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'bloc/dashboard/dashboard_controller.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/project_repository.dart';
import 'ui/dashboard/dashboard_screen.dart';
import 'ui/editor/project_editor_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = ProjectRepository();
  Get.put(repository, permanent: true);
  Get.put(DashboardController(repository), permanent: true);
  runApp(const BulkCertificateEditorApp());
}

class BulkCertificateEditorApp extends StatelessWidget {
  const BulkCertificateEditorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      initialRoute: '/',
      getPages: [
        GetPage(name: '/', page: DashboardScreen.new),
        GetPage(name: '/project', page: ProjectEditorScreen.new),
      ],
    );
  }
}


// use huge icons
// 2. busg are in main dashboard there is moving ot next line its not
// 3. after project ontap user add image when left side adjust means crop in left vertically and cornor means expand or reduce that vertical n hoizontal line
// 4. bottom navbar cant able to navigate to those pages
// 5. in data user can add excel and csv with preview after added user can also add one row
// design all must be in in center user can total zoom and handlesmoothly all edit handle only in bottom side only user with horizontal scrolll category ontap means show subactegory for that category like canva mobile app
// so handle this all and it export solve all those correction