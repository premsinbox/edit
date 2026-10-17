import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../../bloc/dashboard/dashboard_controller.dart';
import '../../data/models/certificate_project.dart';
import '../../data/repositories/project_repository.dart';
import '../../render/certificate_painter.dart';

class DashboardScreen extends GetView<DashboardController> {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bulk Certificate Editor'),
        actions: [
          IconButton(
            tooltip: 'Theme',
            onPressed: () {
              final current = Get.isDarkMode ? ThemeMode.light : ThemeMode.dark;
              Get.changeThemeMode(current);
            },
            icon: const Icon(Icons.contrast),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Obx(
          () => CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: _DashboardHeader(controller: controller),
                ),
              ),
              if (controller.loading.value)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (controller.visibleProjects.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyDashboard(tab: controller.tab.value),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: SliverLayoutBuilder(
                    builder: (context, constraints) {
                      return SliverGrid.builder(
                        itemCount: controller.visibleProjects.length,
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          childAspectRatio: 1.1,
                        ),
                        itemBuilder: (context, index) {
                          final project = controller.visibleProjects[index];
                          return _ProjectCard(project: project);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 360,
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search projects',
                ),
                onChanged: (value) => controller.query.value = value,
              ),
            ),
            FilledButton.icon(
              onPressed: controller.createProject,
              icon: const Icon(Icons.add),
              label: const Text('Create new project'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Obx(
          () => SegmentedButton<DashboardTab>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: DashboardTab.projects,
                icon: Icon(Icons.folder_outlined),
                label: Text('Projects'),
              ),
              ButtonSegment(
                value: DashboardTab.trash,
                icon: Icon(Icons.delete_outline),
                label: Text('Trash'),
              ),
            ],
            selected: {controller.tab.value},
            onSelectionChanged: (value) => controller.tab.value = value.first,
          ),
        ),
      ],
    );
  }
}

class _ProjectCard extends GetView<DashboardController> {
  const _ProjectCard({required this.project});

  final CertificateProject project;

  @override
  Widget build(BuildContext context) {
    final pageCount = project.activeRows.length;
    return Card(
      child: InkWell(
        onTap: () => controller.openProject(project),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ColoredBox(
                color: Theme.of(context).canvasColor,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: CustomPaint(
                    painter: CertificatePainter(
                      project: project,
                      pageIndex: 0,
                      images: const {},
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$pageCount pages · ${_relative(project.updatedAt)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  _ProjectMenu(project: project),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _relative(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) {
      return 'edited just now';
    }
    if (diff.inHours < 1) {
      return 'edited ${diff.inMinutes}m ago';
    }
    if (diff.inDays < 1) {
      return 'edited ${diff.inHours}h ago';
    }
    return 'edited ${diff.inDays}d ago';
  }
}

class _ProjectMenu extends GetView<DashboardController> {
  const _ProjectMenu({required this.project});

  final CertificateProject project;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Project menu',
      onSelected: (value) async {
        switch (value) {
          case 'open':
            controller.openProject(project);
          case 'duplicate':
            await controller.duplicateProject(project);
          case 'template':
            await controller.saveAsTemplate(project);
          case 'backup':
            final file = await Get.find<ProjectRepository>().backupProject(
              project,
            );
            await SharePlus.instance.share(
              ShareParams(title: 'Project backup', files: [XFile(file.path)]),
            );
          case 'trash':
            await controller.moveToTrash(project);
          case 'restore':
            await controller.restore(project);
        }
      },
      itemBuilder:
          (context) => [
            const PopupMenuItem(value: 'open', child: Text('Open')),
            const PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
            const PopupMenuItem(
              value: 'template',
              child: Text('Save as template'),
            ),
            const PopupMenuItem(
              value: 'backup',
              child: Text('Backup and share'),
            ),
            if (project.trashedAt == null)
              const PopupMenuItem(value: 'trash', child: Text('Move to trash'))
            else
              const PopupMenuItem(value: 'restore', child: Text('Restore')),
          ],
    );
  }
}

class _EmptyDashboard extends StatelessWidget {
  const _EmptyDashboard({required this.tab});

  final DashboardTab tab;

  @override
  Widget build(BuildContext context) {
    final text = switch (tab) {
      DashboardTab.projects =>
        'No projects yet. Create a new project to start.',
      DashboardTab.trash =>
        'Trash is empty. Deleted projects stay here for 30 days.',
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center),
      ),
    );
  }
}
