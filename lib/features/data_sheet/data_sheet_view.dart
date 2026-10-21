import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'data_sheet_controller.dart';
import '../../core/widgets/flow_scaffold.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/theme/app_theme.dart';

class DataSheetView extends GetView<DataSheetController> {
  const DataSheetView({super.key});
  @override
  Widget build(BuildContext context) => FlowScaffold(
    title: 'Map your data',
    body: Obx(() {
      controller.flow.revision.value;
      final p = controller.flow.p;
      return LayoutBuilder(
        builder:
            (context, constraints) => SingleChildScrollView(
              child: SizedBox(
                height: math.max(500, constraints.maxHeight),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${p.rows.length} recipients',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          TextButton(
                            onPressed: controller.column,
                            child: const Text('+ Column'),
                          ),
                          TextButton(
                            onPressed: controller.row,
                            child: const Text('+ Row'),
                          ),
                          IconButton(
                            tooltip: 'Import Excel, CSV or TSV',
                            onPressed:
                                controller.busy.value
                                    ? null
                                    : controller.import,
                            icon: const AppIcon('download'),
                          ),
                        ],
                      ),
                    ),
                    if (controller.busy.value) const LinearProgressIndicator(),
                    if (p.headers.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: DropdownButtonFormField<String>(
                          initialValue: p.pairing,
                          decoration: const InputDecoration(
                            labelText: 'Image pairing',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'one',
                              child: Text('One image for all rows'),
                            ),
                            DropdownMenuItem(
                              value: 'order',
                              child: Text('One image per row'),
                            ),
                            DropdownMenuItem(
                              value: 'repeat',
                              child: Text('Repeating sequence'),
                            ),
                            DropdownMenuItem(
                              value: 'match',
                              child: Text('Match by column'),
                            ),
                          ],
                          onChanged:
                              (v) =>
                                  controller.flow.change(() => p.pairing = v!),
                        ),
                      ),
                    if (p.pairing == 'match')
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: DropdownButtonFormField<String>(
                          initialValue:
                              p.headers.contains(p.matchColumn)
                                  ? p.matchColumn
                                  : null,
                          decoration: const InputDecoration(
                            labelText: 'Image filename column',
                          ),
                          items:
                              p.headers
                                  .map(
                                    (h) => DropdownMenuItem(
                                      value: h,
                                      child: Text(h),
                                    ),
                                  )
                                  .toList(),
                          onChanged:
                              (v) => controller.flow.change(
                                () => p.matchColumn = v!,
                              ),
                        ),
                      ),
                    if (p.headers.isNotEmpty)
                      SizedBox(
                        height: 54,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          children: [
                            for (final header in p.headers)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ActionChip(
                                  label: Text(header),
                                  avatar:
                                      controller.mappedColumns.contains(header)
                                          ? const AppIcon(
                                            'check',
                                            size: 14,
                                            color: AppTheme.teal,
                                          )
                                          : null,
                                  backgroundColor:
                                      controller.mappedColumns.contains(header)
                                          ? AppTheme.highlight
                                          : null,
                                  onPressed: () => controller.mapColumn(header),
                                ),
                              ),
                          ],
                        ),
                      ),
                    Expanded(
                      child:
                          p.headers.isEmpty
                              ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const AppIcon(
                                      'file',
                                      size: 56,
                                      color: AppTheme.teal,
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'Turn spreadsheet rows into certificates',
                                    ),
                                    const SizedBox(height: 12),
                                    FilledButton(
                                      onPressed: controller.import,
                                      child: const Text(
                                        'Import .xlsx, .csv or .tsv',
                                      ),
                                    ),
                                  ],
                                ),
                              )
                              : LayoutBuilder(
                                builder:
                                    (context, c) => SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: SizedBox(
                                        width: (p.headers.length * 160.0 + 72)
                                            .clamp(c.maxWidth, double.infinity),
                                        child: Column(
                                          children: [
                                            Container(
                                              color:
                                                  Theme.of(context)
                                                      .colorScheme
                                                      .surfaceContainerHighest,
                                              child: Row(
                                                children: [
                                                  const SizedBox(
                                                    width: 72,
                                                    child: Center(
                                                      child: Text('Use'),
                                                    ),
                                                  ),
                                                  for (final h in p.headers)
                                                    SizedBox(
                                                      width: 160,
                                                      child: Padding(
                                                        padding:
                                                            const EdgeInsets.all(
                                                              12,
                                                            ),
                                                        child: Text(
                                                          h,
                                                          style:
                                                              const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                            Expanded(
                                              child: ListView.builder(
                                                itemCount: p.rows.length,
                                                itemBuilder: (_, i) {
                                                  final row = p.rows[i];
                                                  return Row(
                                                    children: [
                                                      SizedBox(
                                                        width: 72,
                                                        child: Checkbox(
                                                          value: row.enabled,
                                                          onChanged:
                                                              (v) => controller
                                                                  .flow
                                                                  .change(
                                                                    () =>
                                                                        row.enabled =
                                                                            v!,
                                                                  ),
                                                        ),
                                                      ),
                                                      for (final h in p.headers)
                                                        SizedBox(
                                                          width: 160,
                                                          height: 48,
                                                          child: InkWell(
                                                            onTap:
                                                                () => controller
                                                                    .edit(
                                                                      row,
                                                                      h,
                                                                    ),
                                                            child: Container(
                                                              alignment:
                                                                  Alignment
                                                                      .centerLeft,
                                                              padding:
                                                                  const EdgeInsets.all(
                                                                    12,
                                                                  ),
                                                              decoration: const BoxDecoration(
                                                                border: Border(
                                                                  bottom: BorderSide(
                                                                    color:
                                                                        AppTheme
                                                                            .divider,
                                                                  ),
                                                                ),
                                                              ),
                                                              child: Text(
                                                                row.cells[h] ??
                                                                    '',
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  );
                                                },
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                              ),
                    ),
                    if (controller.issues.isNotEmpty)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 150),
                        child: ListView(
                          children:
                              controller.issues
                                  .map(
                                    (issue) => ListTile(
                                      dense: true,
                                      title: Text(
                                        issue.$2,
                                        style: TextStyle(
                                          color:
                                              issue.$1 == 'error'
                                                  ? Theme.of(
                                                    context,
                                                  ).colorScheme.error
                                                  : null,
                                          fontSize: 12,
                                        ),
                                      ),
                                      leading: Text(issue.$1),
                                      trailing: TextButton(
                                        onPressed:
                                            () => controller.flow.change(
                                              () =>
                                                  p.ignoredIssues.add(issue.$2),
                                            ),
                                        child: const Text('Ignore'),
                                      ),
                                    ),
                                  )
                                  .toList(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
      );
    }),
    bottom: Padding(
      padding: const EdgeInsets.all(16),
      child: Obx(() {
        controller.flow.revision.value;
        return FilledButton(
          onPressed:
              controller.flow.p.activeRows.isEmpty
                  ? null
                  : () => controller.flow.go(2),
          child: const Text('Next: Design'),
        );
      }),
    ),
  );
}
