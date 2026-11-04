import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/option_pill.dart';
import '../../core/utils/output_names.dart';
import 'package:get/get.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/flow_scaffold.dart';
import '../../data/services/code_sheet_renderer.dart';
import '../export/code_layout_controls.dart';
import '../export/code_page_picker.dart';
import 'preview_controller.dart';
import 'production_workspace.dart';
import 'filename_sheet.dart';
import '../ads/ad_placements.dart';
import '../ads/ad_policy.dart';

class CodePrintPreview extends StatelessWidget {
  const CodePrintPreview({super.key, required this.controller});
  final PreviewController controller;
  Future<void> choose() async {
    final original = controller.flow.p;
    final result = await openCodePagePicker(
      original,
      controller.flow.selectedPages.toSet(),
    );
    if (result == null ||
        controller.isClosed ||
        !identical(controller.flow.project.value, original)) {
      return;
    }
    controller.flow.selectedPages.assignAll(result);
  }

  Future<void> findCode() async {
    final project = controller.flow.p;
    final choice = await showAppSheet<({String rowId, bool edit})>(
      'Find a code',
      _CodeSearch(controller: controller),
      scrollable: false,
    );
    if (choice == null ||
        controller.isClosed ||
        !identical(controller.flow.project.value, project)) {
      return;
    }
    final row =
        project.activeRows.where((r) => r.id == choice.rowId).firstOrNull;
    if (row == null) return;
    if (choice.edit) {
      controller.open(row);
    } else {
      await openProductionWorkspace(
        controller.flow,
        row,
        project.activeRows.indexOf(row),
      );
    }
  }

  @override
  Widget build(BuildContext context) => FlowScaffold(
    title: 'Print preview',
    body: Obx(() {
      final c = controller, flow = c.flow;
      flow.revision.value;
      final p = flow.p, layout = p.codeLayout, active = p.activeRows;
      final selected = flow.selectedPages.toSet();
      final rows =
          selected.isEmpty
              ? active
              : active.where((r) => selected.contains(r.id)).toList();
      final capacity = layout.capacity.clamp(1, 1000),
          pages = (rows.length / capacity).ceil();
      final adPages = AdListIndex(
        pages,
        every: adPlacementsEnabled && pages > 0 ? (pages < 2 ? 1 : 2) : 0,
      );
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Print preview',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Find a code',
                        onPressed: findCode,
                        icon: const AppIcon('search'),
                      ),
                      IconButton(
                        tooltip: 'Filenames',
                        onPressed: () => openFilenameSheet(flow),
                        icon: const AppIcon('file'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  CodeLayoutChoices(flow: flow),
                  const SizedBox(height: 12),
                  Text(
                    printLayoutLabel(layout),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed:
                            rows.isEmpty || layout.error != null
                                ? null
                                : choose,
                        icon: const AppIcon('check', size: 18),
                        label: const Text('Choose pages'),
                      ),
                      if (selected.isNotEmpty)
                        TextButton(
                          onPressed: flow.selectedPages.clear,
                          child: const Text('Show all'),
                        ),
                      Text(
                        '${rows.length} codes · $pages page${pages == 1 ? '' : 's'}',
                      ),
                    ],
                  ),
                  if (c.codeErrors.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => flow.go(1),
                      icon: const AppIcon('warning', size: 18),
                      label: Text('${c.codeErrors.length} rows need attention'),
                    ),
                ],
              ),
            ),
          ),
          if (layout.error != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(layout.error!),
                      TextButton(
                        onPressed: () => openCodeLayout(flow),
                        child: const Text('Adjust layout'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (rows.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text('Add values in Data to see your codes.'),
              ),
            )
          else
            SliverList.builder(
              itemCount: adPages.count,
              itemBuilder: (context, position) {
                if (adPages.isAd(position)) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SponsoredCard(
                      key: ValueKey('preview-${p.id}-$position'),
                      placement: 'preview-${p.id}-$position',
                    ),
                  );
                }
                final page = adPages.dataIndex(position);
                final batch = rows.sublist(
                  page * capacity,
                  ((page + 1) * capacity).clamp(0, rows.length),
                );
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Page ${page + 1}',
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                              TextButton.icon(
                                onPressed:
                                    () => Get.to<void>(
                                      () => ProductionWorkspace(
                                        flow: flow,
                                        rowId: batch.first.id,
                                        index: active.indexOf(batch.first),
                                        sheetRowIds:
                                            batch.map((r) => r.id).toList(),
                                      ),
                                    ),
                                icon: const AppIcon('fit', size: 18),
                                label: const Text('Zoom'),
                              ),
                            ],
                          ),
                          RepaintBoundary(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                border: Border.all(
                                  color:
                                      Theme.of(
                                        context,
                                      ).colorScheme.outlineVariant,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: .04),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: CodeSheetThumbnail(
                                project: p,
                                rows: batch,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      );
    }),
    bottom: Padding(
      padding: const EdgeInsets.all(16),
      child: Obx(
        () => SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed:
                controller.flow.p.activeRows.isEmpty ||
                        controller.flow.p.codeLayout.error != null
                    ? null
                    : () => controller.flow.go(4),
            child: const Text('Next: Export'),
          ),
        ),
      ),
    ),
  );
}

class _CodeSearch extends StatelessWidget {
  const _CodeSearch({required this.controller});
  final PreviewController controller;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder:
        (context, box) => SizedBox(
          height: math.min(560, box.maxHeight),
          child: Obx(() {
            controller.flow.revision.value;
            final rows = controller.rows,
                names = OutputNames.all(controller.flow.p);
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        key: const ValueKey('code-search'),
                        initialValue: controller.query.value,
                        onChanged: (v) => controller.query.value = v,
                        decoration: const InputDecoration(
                          labelText: 'Search values or filenames',
                          prefixIcon: Padding(
                            padding: EdgeInsets.all(12),
                            child: AppIcon('search'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final filter in ['All', 'Edited', 'Warnings'])
                            OptionPill(
                              label: filter,
                              selected: controller.filter.value == filter,
                              onTap: () => controller.filter.value = filter,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                if (rows.isEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No codes match your search.'),
                    ),
                  )
                else
                  SliverList.builder(
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final row = rows[i];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          names[row.id] ?? 'Code ${i + 1}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          controller.codeErrors[row.id]?.join(' ') ??
                              row.cells.values.join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        leading:
                            controller.warning(row)
                                ? const AppIcon('warning')
                                : AppIcon(
                                  controller.flow.p.generationMode == 'qr'
                                      ? 'qr'
                                      : 'barcode',
                                ),
                        onTap:
                            () =>
                                Get.back(result: (rowId: row.id, edit: false)),
                        trailing: IconButton(
                          tooltip: 'Edit this code',
                          onPressed:
                              () =>
                                  Get.back(result: (rowId: row.id, edit: true)),
                          icon: const AppIcon('pen'),
                        ),
                      );
                    },
                  ),
              ],
            );
          }),
        ),
  );
}
