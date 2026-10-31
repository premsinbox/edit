import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/widgets/app_icon.dart';
import 'package:get/get.dart';
import '../../core/widgets/app_sheet.dart';
import '../editor/project_flow_controller.dart';
import '../export/export_controller.dart';

Future<void> openGenerationHistory(ProjectFlowController flow) async {
  final original = flow.p;
  await showAppSheet(
    'Generation history',
    original.generationHistory.isEmpty
        ? const Text(
          'Your completed exports will appear here. Projects and templates remain available on the dashboard.',
        )
        : Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in original.generationHistory)
              ListTile(
                leading: const AppIcon('history'),
                title: Text(
                  '${(entry['format'] as String? ?? 'output').toUpperCase()} · ${entry['count'] ?? 0} ${original.isCodeGeneration ? 'codes' : 'pages'}',
                ),
                subtitle: Text(
                  (entry['created'] as String? ?? '')
                      .replaceFirst('T', ' ')
                      .split('.')
                      .first,
                ),
                onTap: () async {
                  final files = List<String>.from(entry['files'] ?? []);
                  var available = true;
                  for (final file in files) {
                    if (!await File(file).exists()) available = false;
                  }
                  if (!identical(flow.project.value, original)) return;
                  if (!available || files.isEmpty) {
                    await showAppSheet(
                      'Output unavailable',
                      const Text(
                        'These files have been moved or removed. Export the current project again.',
                      ),
                    );
                    return;
                  }
                  Get.back();
                  if (Get.currentRoute == '/export' &&
                      Get.isRegistered<ExportController>()) {
                    Get.find<ExportController>().openHistory(entry);
                  } else {
                    flow.go(4, arguments: {'exportHistory': entry});
                  }
                },
              ),
          ],
        ),
  );
}
