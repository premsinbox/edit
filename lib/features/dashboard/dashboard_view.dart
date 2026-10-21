import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dashboard_controller.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/theme/app_theme.dart';

class DashboardView extends GetView<DashboardController> {
  const DashboardView({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Bulk Image'),
      actions: [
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
    body: Column(
      children: [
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
                                    ? AppTheme.teal
                                    : AppTheme.muted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 3,
                          color:
                              controller.trash.value == value
                                  ? AppTheme.teal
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
                              style: Theme.of(context).textTheme.titleLarge,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              controller.trash.value
                                  ? 'Projects are retained for 30 days.'
                                  : 'Create a project, add your design and import a spreadsheet.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppTheme.muted),
                            ),
                          ],
                        ),
                      ),
                    )
                    : ListView.separated(
                      itemCount: controller.filtered.length,
                      separatorBuilder:
                          (_, __) => const Divider(indent: 80, height: 1),
                      itemBuilder: (context, i) {
                        final p = controller.filtered[i];
                        final duration = DateTime.now().difference(p.edited);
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
                                        color: AppTheme.highlight,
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
                                                const AppIcon('image'),
                                      ),
                            ),
                          ),
                          title: Text(
                            p.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text('${p.activeRows.length} pages'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Edited ${duration.inDays > 0
                                    ? '${duration.inDays}d'
                                    : duration.inHours > 0
                                    ? '${duration.inHours}h'
                                    : '${duration.inMinutes}m'} ago',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.muted,
                                ),
                              ),
                              PopupMenuButton<String>(
                                icon: const AppIcon('more'),
                                onSelected: (a) => controller.action(p, a),
                                itemBuilder:
                                    (_) =>
                                        p.trashed != null
                                            ? [
                                              const PopupMenuItem(
                                                value: 'restore',
                                                child: Text('Restore'),
                                              ),
                                            ]
                                            : [
                                              const PopupMenuItem(
                                                value: 'duplicate',
                                                child: Text('Duplicate'),
                                              ),
                                              const PopupMenuItem(
                                                value: 'backup',
                                                child: Text('Backup'),
                                              ),
                                              const PopupMenuItem(
                                                value: 'trash',
                                                child: Text('Move to trash'),
                                              ),
                                            ],
                              ),
                            ],
                          ),
                          onLongPress:
                              () => controller.action(
                                p,
                                p.trashed == null ? 'duplicate' : 'restore',
                              ),
                        );
                      },
                    ),
          ),
        ),
      ],
    ),
  );
}
