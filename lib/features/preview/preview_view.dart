import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'preview_controller.dart';
import '../../core/widgets/flow_scaffold.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/certificate_renderer.dart';

class PreviewView extends GetView<PreviewController> {
  const PreviewView({super.key});
  @override
  Widget build(BuildContext context) => FlowScaffold(
    title: 'Preview certificates',
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            onChanged: (v) => controller.query.value = v,
            decoration: const InputDecoration(
              hintText: 'Search recipients',
              prefixIcon: Padding(
                padding: EdgeInsets.all(12),
                child: AppIcon('search'),
              ),
            ),
          ),
        ),
        Obx(
          () => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in ['All', 'Edited', 'Warnings'])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(f),
                      selected: controller.filter.value == f,
                      onSelected: (_) => controller.filter.value = f,
                    ),
                  ),
                TextButton(
                  onPressed:
                      () => controller.flow.selectedPages.assignAll(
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
        Expanded(
          child: Obx(() {
            controller.flow.revision.value;
            final rows = controller.rows;
            return LayoutBuilder(
              builder:
                  (context, c) => GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: (c.maxWidth / 135).floor().clamp(3, 8),
                      childAspectRatio: .85,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: rows.length + 1,
                    itemBuilder: (_, i) {
                      final row = i == 0 ? null : rows[i - 1];
                      final edited =
                          row != null &&
                          controller.flow.p.overrides[row.id]?.isNotEmpty ==
                              true;
                      return InkWell(
                        onTap: () => controller.open(row),
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color:
                                  row == null
                                      ? AppTheme.teal
                                      : AppTheme.divider,
                              width: row == null ? 2 : 1,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                child: Center(
                                  child: CertificateThumbnail(
                                    project: controller.flow.p,
                                    row: row,
                                    index:
                                        row == null
                                            ? 0
                                            : controller.flow.p.activeRows
                                                .indexWhere(
                                                  (r) => r.id == row.id,
                                                ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                height: 34,
                                child: Row(
                                  children: [
                                    if (row != null)
                                      SizedBox(
                                        width: 30,
                                        child: Obx(
                                          () => Checkbox(
                                            value: controller.flow.selectedPages
                                                .contains(row.id),
                                            onChanged: (v) {
                                              if (v == true) {
                                                controller.flow.selectedPages
                                                    .add(row.id);
                                              } else {
                                                controller.flow.selectedPages
                                                    .remove(row.id);
                                              }
                                            },
                                          ),
                                        ),
                                      ),
                                    Expanded(
                                      child: Text(
                                        row == null
                                            ? 'Master'
                                            : row.cells.values.firstOrNull ??
                                                'Page $i',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (edited)
                                      PopupMenuButton<String>(
                                        padding: EdgeInsets.zero,
                                        icon: const AppIcon('more', size: 14),
                                        onSelected: (v) {
                                          if (v == 'reset') {
                                            controller.reset(row);
                                          } else {
                                            controller.flow.promotePage(row);
                                          }
                                        },
                                        itemBuilder:
                                            (_) => [
                                              const PopupMenuItem(
                                                value: 'reset',
                                                child: Text('Reset to master'),
                                              ),
                                              const PopupMenuItem(
                                                value: 'apply',
                                                child: Text(
                                                  'Apply to all pages',
                                                ),
                                              ),
                                            ],
                                      ),
                                  ],
                                ),
                              ),
                              if (edited)
                                const Text(
                                  'Edited',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: AppTheme.teal,
                                  ),
                                ),
                              if (row != null && controller.warning(row))
                                const Text(
                                  'Warnings',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.orange,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
            );
          }),
        ),
      ],
    ),
    bottom: Padding(
      padding: const EdgeInsets.all(16),
      child: Obx(
        () => FilledButton(
          onPressed: () => controller.flow.go(4),
          child: Text(
            controller.flow.selectedPages.isEmpty
                ? 'Next: Export all'
                : 'Export ${controller.flow.selectedPages.length} selected',
          ),
        ),
      ),
    ),
  );
}
