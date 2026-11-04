import '../../core/widgets/bento_widgets.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../ads/ads_service.dart';
import 'package:get/get.dart';
import 'package:file_picker/file_picker.dart';
import '../../data/services/app_settings.dart';
import '../../data/repositories/project_repository.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/option_pill.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/utils/feedback.dart';

class SettingsController extends GetxController {
  late AppSettings settings;
  final choosingPath = false.obs;
  @override
  void onInit() {
    super.onInit();
    settings =
        Get.isRegistered<AppSettings>()
            ? Get.find<AppSettings>()
            : Get.put(
              AppSettings(Get.find<ProjectRepository>().root),
              permanent: true,
            );
  }

  Future<void> choosePath() async {
    if (choosingPath.value) return;
    choosingPath.value = true;
    Directory? probe;
    try {
      final path = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Choose export folder',
      );
      if (path == null || isClosed) {
        return;
      }
      final dir = await Directory(path).create(recursive: true);
      probe = await dir.createTemp('.bulk-image-check-');
      await File('${probe.path}/check').writeAsString('');
      if (isClosed) return;
      final previous = settings.exportPath.value;
      settings.exportPath.value = path;
      try {
        await settings.persist();
      } catch (_) {
        settings.exportPath.value = previous;
        rethrow;
      }
    } catch (e) {
      notice('This folder cannot be used: $e');
    } finally {
      try {
        if (probe != null && await probe.exists()) {
          await probe.delete(recursive: true);
        }
      } on FileSystemException {
        /* Folder access may have changed while picking. */
      }
      choosingPath.value = false;
    }
  }

  Future<void> licenses() async {
    final values = await LicenseRegistry.licenses.toList();
    if (isClosed) return;
    showAppSheet(
      'Open-source licenses',
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in values)
            ExpansionTile(
              title: Text(item.packages.join(', ')),
              children: [
                SelectableText(item.paragraphs.map((p) => p.text).join('\n\n')),
              ],
            ),
        ],
      ),
    );
  }
}

class SettingsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => SettingsController());
  }
}

class SettingsView extends GetView<SettingsController> {
  const SettingsView({super.key});
  @override
  Widget build(BuildContext context) {
    final s = controller.settings;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => Get.back(),
                  icon: const AppIcon('back'),
                ),
                Text(
                  'Settings',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Appearance',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  Obx(
                    () => Wrap(
                      children: [
                        for (final mode in ThemeMode.values)
                          OptionPill(
                            label:
                                mode.name[0].toUpperCase() +
                                mode.name.substring(1),
                            selected: s.mode.value == mode,
                            onTap: () => s.setTheme(mode),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Files & storage',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Project storage'),
                    subtitle: SelectableText(s.root.path),
                    trailing: const AppIcon('lock', size: 18),
                  ),
                  Obx(
                    () => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Export folder'),
                      subtitle: Text(
                        s.exportPath.value.isEmpty
                            ? 'App storage (default)'
                            : s.exportPath.value,
                      ),
                      trailing: const AppIcon('file'),
                      onTap:
                          controller.choosingPath.value
                              ? null
                              : controller.choosePath,
                    ),
                  ),
                  Obx(
                    () =>
                        s.exportPath.isEmpty
                            ? const SizedBox.shrink()
                            : TextButton(
                              onPressed: () {
                                s.exportPath.value = '';
                                s.persist();
                              },
                              child: const Text('Reset export folder'),
                            ),
                  ),
                  Obx(
                    () => AppSwitchTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('High quality previews'),
                      subtitle: const Text('Sharper artwork while zooming'),
                      value: s.highQuality.value,
                      onChanged: (v) {
                        s.highQuality.value = v;
                        s.persist();
                      },
                    ),
                  ),
                  const Divider(height: 32),
                  Text(
                    'Bulk Image',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Version 1.0.0',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  if (Get.isRegistered<AdsService>())
                    Obx(
                      () =>
                          Get.find<AdsService>().privacyRequired.value
                              ? ListTile(
                                leading: const AppIcon('lock'),
                                title: const Text('Ad privacy choices'),
                                onTap:
                                    Get.find<AdsService>().showPrivacyChoices,
                              )
                              : const SizedBox.shrink(),
                    ),
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Works offline'),
                    subtitle: Text(
                      'Projects autosave on this device. Backups are available from the dashboard.',
                    ),
                  ),
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Free packages & bundled fonts'),
                    subtitle: Text('No subscription or account required.'),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Open-source licenses'),
                    trailing: const AppIcon('next'),
                    onTap: controller.licenses,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
