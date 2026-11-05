import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dashboard_controller.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/bento_widgets.dart';
import '../../domain/entities/project.dart';
import '../ads/ad_placements.dart';
import '../ads/ad_policy.dart';

class DashboardView extends GetView<DashboardController> {
  const DashboardView({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        'Bulk Image',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      actions: [
        IconButton(
          tooltip: 'Settings',
          onPressed: () => Get.toNamed('/settings'),
          icon: const AppIcon('settings'),
        ),
        IconButton(
          tooltip: 'Restore backup',
          onPressed: controller.restoreBackup,
          icon: const AppIcon('download'),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton(
      onPressed: controller.create,
      tooltip: 'Create project',
      child: const AppIcon('add', size: 28),
    ),
    bottomNavigationBar: const AdBannerDock(),
    body: Obx(() {
      final rows = controller.filtered;
      final ads = AdListIndex(
        rows.length,
        adPositions: adPlacementsEnabled ? const [1, 3] : const [],
      );
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Create something\ngreat, in bulk.',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontSize: 30,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: category(context, false)),
                      const SizedBox(width: 12),
                      Expanded(child: category(context, true)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    onChanged: (v) => controller.query.value = v,
                    decoration: const InputDecoration(
                      hintText: 'Search projects',
                      prefixIcon: Padding(
                        padding: EdgeInsets.all(12),
                        child: AppIcon('search'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  BentoSegmented<bool>(
                    value: controller.trash.value,
                    options: const {false: 'Projects', true: 'Trash'},
                    onChanged: (v) => controller.trash.value = v,
                  ),
                ],
              ),
            ),
          ),
          if (controller.loading.value)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (controller.filtered.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 20, 32, 100),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppIcon(
                      controller.generationMode.value == 'certificate'
                          ? 'image'
                          : 'qr',
                      size: 44,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      controller.trash.value
                          ? 'Trash is empty'
                          : 'One design. Every recipient.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      controller.trash.value
                          ? 'Projects are retained for 30 days.'
                          : 'Create a project and add your data to get started.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
              sliver: SliverList.builder(
                itemCount: ads.count,
                itemBuilder:
                    (context, i) =>
                        ads.isAd(i)
                            ? SponsoredCard(
                              key: ValueKey(
                                'dashboard-${controller.generationMode.value}-$i',
                              ),
                              placement:
                                  'dashboard-${controller.generationMode.value}-$i',
                            )
                            : Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: projectCard(
                                context,
                                rows[ads.dataIndex(i)],
                              ),
                            ),
              ),
            ),
        ],
      );
    }),
  );
  Widget category(BuildContext context, bool codes) {
    final selected =
            (controller.generationMode.value != 'certificate') == codes,
        c = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap:
              () =>
                  controller.generationMode.value =
                      codes ? 'qr' : 'certificate',
          child: BentoCard(
            highlighted: selected,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(codes ? 'qr' : 'image', color: c.primary),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Text(
                    codes ? 'QR & barcodes' : 'Certificates & images',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${controller.categoryCount(codes)}',
                  style: TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                    color: c.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  controller.categoryCount(codes) == 1 ? 'project' : 'projects',
                  style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget projectCard(BuildContext context, Project p) {
    final elapsed = DateTime.now().difference(p.edited),
        c = Theme.of(context).colorScheme;
    return BentoCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        onTap: p.trashed == null ? () => controller.open(p) : null,
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 52,
            height: 52,
            child:
                p.images.isEmpty
                    ? ColoredBox(
                      color: c.primaryContainer,
                      child: AppIcon(
                        p.isCodeGeneration ? 'qr' : 'image',
                        color: c.primary,
                      ),
                    )
                    : Image.file(
                      File(p.images.first.path),
                      cacheWidth: 104,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const AppIcon('image'),
                    ),
          ),
        ),
        title: Text(
          p.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${p.activeRows.length} ${p.isCodeGeneration ? 'codes' : 'pages'} · Edited ${elapsed.inDays > 0
              ? '${elapsed.inDays}d'
              : elapsed.inHours > 0
              ? '${elapsed.inHours}h'
              : '${elapsed.inMinutes.clamp(0, 59)}m'} ago',
        ),
        trailing: PopupMenuButton<String>(
          icon: const AppIcon('more'),
          onSelected: (a) => controller.action(p, a),
          itemBuilder:
              (_) =>
                  p.trashed != null
                      ? const [
                        PopupMenuItem(value: 'restore', child: Text('Restore')),
                      ]
                      : const [
                        PopupMenuItem(
                          value: 'duplicate',
                          child: Text('Duplicate'),
                        ),
                        PopupMenuItem(value: 'backup', child: Text('Backup')),
                        PopupMenuItem(
                          value: 'trash',
                          child: Text('Move to trash'),
                        ),
                      ],
        ),
      ),
    );
  }
}
