import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dashboard_controller.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/option_pill.dart';

class DashboardView extends GetView<DashboardController> {
  const DashboardView({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Bulk Image'),
      actions: [
        IconButton(
          tooltip: 'Settings',
          onPressed: () => Get.toNamed('/settings'),
          icon: const AppIcon('settings', color: Colors.white),
        ),
        IconButton(
          tooltip: 'Restore backup',
          onPressed: controller.restoreBackup,
          icon: const AppIcon('download', color: Colors.white),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton(
      onPressed: controller.create,
      child: const AppIcon('add', size: 28),
    ),
    body: LayoutBuilder(
      builder:
          (context, limits) => SingleChildScrollView(
            child: SizedBox(
              height: math.max(360, limits.maxHeight),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
                    child: Obx(
                      () => Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final e
                              in {
                                'certificate': 'Certificate',
                                'qr': 'QR Code',
                                'barcode': 'Barcode',
                              }.entries)
                            OptionPill(
                              label: e.value,
                              selected:
                                  controller.generationMode.value == e.key,
                              onTap:
                                  () => controller.generationMode.value = e.key,
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextField(
                      onChanged: (v) => controller.query.value = v,
                      decoration: const InputDecoration(
                        hintText: 'Search projects',
                        prefixIcon: Padding(
                          padding: EdgeInsets.all(12),
                          child: AppIcon('search'),
                        ),
                      ),
                    ),
                  ),
                  Obx(
                    () => Row(
                      children: [
                        for (final value in [false, true])
                          Expanded(
                            child: TextButton(
                              onPressed: () => controller.trash.value = value,
                              child: Column(
                                children: [
                                  Text(
                                    value ? 'Trash' : 'Projects',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color:
                                          controller.trash.value == value
                                              ? Theme.of(
                                                context,
                                              ).colorScheme.primary
                                              : Theme.of(
                                                context,
                                              ).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    height: 2,
                                    color:
                                        controller.trash.value == value
                                            ? Theme.of(
                                              context,
                                            ).colorScheme.primary
                                            : Colors.transparent,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Obx(
                      () =>
                          controller.loading.value
                              ? const Center(child: CircularProgressIndicator())
                              : controller.filtered.isEmpty
                              ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(32),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const AppIcon(
                                        'image',
                                        size: 56,
                                        color: AppTheme.teal,
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        controller.trash.value
                                            ? 'Trash is empty'
                                            : 'One design. Every recipient.',
                                        style:
                                            Theme.of(
                                              context,
                                            ).textTheme.titleLarge,
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        controller.trash.value
                                            ? 'Projects are retained for 30 days.'
                                            : 'Create a project, add your design and import a spreadsheet.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color:
                                              Theme.of(
                                                context,
                                              ).colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              : ListView.separated(
                                itemCount: controller.filtered.length,
                                separatorBuilder:
                                    (_, __) =>
                                        const Divider(indent: 80, height: 1),
                                itemBuilder: (context, i) {
                                  final p = controller.filtered[i];
                                  final duration = DateTime.now().difference(
                                    p.edited,
                                  );
                                  return ListTile(
                                    onTap:
                                        p.trashed == null
                                            ? () => controller.open(p)
                                            : null,
                                    leading: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: SizedBox(
                                        width: 48,
                                        height: 48,
                                        child:
                                            p.images.isEmpty
                                                ? Container(
                                                  color:
                                                      Theme.of(context)
                                                          .colorScheme
                                                          .primaryContainer,
                                                  child: const AppIcon(
                                                    'image',
                                                    color: AppTheme.teal,
                                                  ),
                                                )
                                                : Image.file(
                                                  File(p.images.first.path),
                                                  cacheWidth: 96,
                                                  fit: BoxFit.cover,
                                                  errorBuilder:
                                                      (_, __, ___) =>
                                                          const AppIcon(
                                                            'image',
                                                          ),
                                                ),
                                      ),
                                    ),
                                    title: Text(
                                      p.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${p.activeRows.length} pages · Edited ${duration.inDays > 0
                                          ? '${duration.inDays}d'
                                          : duration.inHours > 0
                                          ? '${duration.inHours}h'
                                          : '${duration.inMinutes.clamp(0, 59)}m'} ago',
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        PopupMenuButton<String>(
                                          icon: const AppIcon('more'),
                                          onSelected:
                                              (a) => controller.action(p, a),
                                          itemBuilder:
                                              (_) =>
                                                  p.trashed != null
                                                      ? [
                                                        const PopupMenuItem(
                                                          value: 'restore',
                                                          child: Text(
                                                            'Restore',
                                                          ),
                                                        ),
                                                      ]
                                                      : [
                                                        const PopupMenuItem(
                                                          value: 'duplicate',
                                                          child: Text(
                                                            'Duplicate',
                                                          ),
                                                        ),
                                                        const PopupMenuItem(
                                                          value: 'backup',
                                                          child: Text('Backup'),
                                                        ),
                                                        const PopupMenuItem(
                                                          value: 'trash',
                                                          child: Text(
                                                            'Move to trash',
                                                          ),
                                                        ),
                                                      ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                    ),
                  ),
                ],
              ),
            ),
          ),
    ),
  );
}
