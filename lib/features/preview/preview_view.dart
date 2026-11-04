import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'preview_controller.dart';
import 'code_print_preview.dart';
import '../ads/ad_placements.dart';
import 'filename_sheet.dart';
import 'production_workspace.dart';
import 'generation_history.dart';
import '../../domain/entities/project.dart';
import '../../core/widgets/flow_scaffold.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/option_pill.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/utils/output_names.dart';
import '../../data/services/certificate_renderer.dart';

class PreviewView extends GetView<PreviewController> {
  const PreviewView({super.key});
  @override
  Widget build(BuildContext context) =>
      controller.flow.p.isCodeGeneration
          ? CodePrintPreview(controller: controller)
          : FlowScaffold(
            title: 'Preview certificates',
            body: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => openGenerationHistory(controller.flow),
                      child: const Text('Previous exports'),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            onChanged: (v) => controller.query.value = v,
                            decoration: const InputDecoration(
                              hintText: 'Search pages',
                              prefixIcon: Padding(
                                padding: EdgeInsets.all(12),
                                child: AppIcon('search'),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Tooltip(
                          message: 'Filenames',
                          child: OutlinedButton.icon(
                            onPressed: () => openFilenameSheet(controller.flow),
                            icon: const AppIcon('file', size: 18),
                            label: const Text('Filenames'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 48,
                    child: Obx(
                      () => ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          for (final filter in ['All', 'Edited', 'Warnings'])
                            OptionPill(
                              label: filter,
                              selected: controller.filter.value == filter,
                              onTap: () => controller.filter.value = filter,
                              compact: true,
                            ),
                          TextButton(
                            onPressed:
                                () => controller.flow.selectedPages.addAll(
                                  controller.rows.map((r) => r.id),
                                ),
                            child: const Text('Select all'),
                          ),
                          TextButton(
                            onPressed: controller.flow.selectedPages.clear,
                            child: const Text('Clear'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SponsoredCard(
                      placement: 'certificate-preview-${controller.flow.p.id}',
                    ),
                  ),
                ),
                Obx(() {
                  controller.flow.revision.value;
                  final rows = controller.rows,
                      p = controller.flow.p,
                      names = OutputNames.all(p),
                      active = p.activeRows;
                  final indexes = {
                    for (var i = 0; i < active.length; i++) active[i].id: i,
                  };
                  if (rows.isEmpty) {
                    return const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: Text('No pages match your search.')),
                    );
                  }
                  return SliverLayoutBuilder(
                    builder:
                        (context, limits) => SliverPadding(
                          padding: const EdgeInsets.all(16),
                          sliver: SliverGrid(
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: (limits.crossAxisExtent / 190)
                                      .floor()
                                      .clamp(2, 6),
                                  childAspectRatio: .9,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                ),
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => page(
                                context,
                                rows[index],
                                indexes[rows[index].id]!,
                                names[rows[index].id]!,
                              ),
                              childCount: rows.length,
                            ),
                          ),
                        ),
                  );
                }),
              ],
            ),
            bottom:
                MediaQuery.viewInsetsOf(context).bottom > 0
                    ? null
                    : Padding(
                      padding: const EdgeInsets.all(16),
                      child: Obx(
                        () => SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed:
                                controller.flow.p.activeRows.isEmpty
                                    ? null
                                    : () => controller.flow.go(4),
                            child: Text(
                              controller.flow.p.activeRows.every(
                                    (row) =>
                                        !controller.flow.selectedPages.contains(
                                          row.id,
                                        ),
                                  )
                                  ? 'Next: Export all'
                                  : 'Export ${controller.flow.p.activeRows.where((row) => controller.flow.selectedPages.contains(row.id)).length} selected',
                            ),
                          ),
                        ),
                      ),
                    ),
          );
  Widget page(BuildContext context, Recipient row, int index, String filename) {
    final p = controller.flow.p,
        colors = Theme.of(context).colorScheme,
        edited = p.overrides[row.id]?.isNotEmpty == true;
    return Obx(() {
      final selected = controller.flow.selectedPages.contains(row.id);
      return Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
            width: selected ? 1.5 : .7,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => controller.open(row),
          onLongPress:
              () => openProductionWorkspace(controller.flow, row, index),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Center(
                          child: CertificateThumbnail(
                            project: p,
                            row: row,
                            index: index,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 4,
                      top: 4,
                      child: Checkbox(
                        value: selected,
                        onChanged: (_) => controller.toggle(row),
                      ),
                    ),
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface.withValues(alpha: .95),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 4, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            filename,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            edited
                                ? 'Edited'
                                : controller.warning(row)
                                ? 'Check data'
                                : row.cells.values.firstOrNull ??
                                    'Page ${index + 1}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Zoom preview',
                      onPressed:
                          () => openProductionWorkspace(
                            controller.flow,
                            row,
                            index,
                          ),
                      icon: const AppIcon('fit', size: 18),
                    ),
                    if (edited)
                      IconButton(
                        tooltip: 'Page options',
                        onPressed:
                            () => showAppSheet(
                              'Page options',
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ListTile(
                                    title: const Text('Reset page edits'),
                                    onTap: () {
                                      Get.back();
                                      controller.reset(row);
                                    },
                                  ),
                                  ListTile(
                                    title: const Text(
                                      'Apply changes to all pages',
                                    ),
                                    onTap: () {
                                      Get.back();
                                      controller.flow.promotePage(row);
                                    },
                                  ),
                                ],
                              ),
                            ),
                        icon: const AppIcon('more', size: 18),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}
