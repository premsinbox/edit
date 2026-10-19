import 'dart:io';
import 'dart:ui' as ui;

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
        title: const Text('Bulk Image'),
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
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: (constraints.crossAxisExtent / 280)
                              .floor()
                              .clamp(1, 4),
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          mainAxisExtent: 270,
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
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search, size: 32),
                  hintText: 'Search projects',
                ),
                onChanged: (value) => controller.query.value = value,
              ),
            ),
            const SizedBox(width: 12),
            IconButton.filled(
              tooltip: 'Create new project',
              onPressed: controller.createProject,
              iconSize: 40,
              padding: const EdgeInsets.all(12),
              icon: const Icon(Icons.add),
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
                  child: _ProjectPreview(project: project),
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
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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

class _ProjectPreview extends StatefulWidget {
  const _ProjectPreview({required this.project});
  final CertificateProject project;

  @override
  State<_ProjectPreview> createState() => _ProjectPreviewState();
}

class _ProjectPreviewState extends State<_ProjectPreview> {
  Map<String, ui.Image> _images = {};
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _ProjectPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.project != widget.project) _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final loaded = <String, ui.Image>{};
    final project = widget.project;
    final paths = <String>{
      for (final background in project.backgrounds)
        if (background.path != null) background.path!,
      for (final background in project.pageBackgroundOverrides.values)
        if (background.path != null) background.path!,
      for (final element in CertificatePainter.elementsForPage(project, 0))
        if (element.assetPath != null) element.assetPath!,
    };
    for (final path in paths) {
      try {
        final codec = await ui.instantiateImageCodec(
          await File(path).readAsBytes(),
          targetWidth: 480,
        );
        try {
          loaded[path] = (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      } catch (_) {
        /* A missing asset keeps the project card accessible. */
      }
    }
    if (!mounted || generation != _generation) {
      for (final image in loaded.values) {
        image.dispose();
      }
      return;
    }
    final previous = _images;
    setState(() => _images = loaded);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final image in previous.values) {
        image.dispose();
      }
    });
  }

  @override
  void dispose() {
    _generation++;
    for (final image in _images.values) {
      image.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: AspectRatio(
      aspectRatio: widget.project.pageSize.aspectRatio,
      child: CustomPaint(
        painter: CertificatePainter(
          project: widget.project,
          pageIndex: 0,
          images: _images,
        ),
        child: const SizedBox.expand(),
      ),
    ),
  );
}
