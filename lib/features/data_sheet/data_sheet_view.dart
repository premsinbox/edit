import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'data_sheet_controller.dart';
import 'code_source_sheet.dart';
import '../ads/ad_placements.dart';
import '../ads/ad_policy.dart';
import '../../core/widgets/flow_scaffold.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/bento_widgets.dart';
import '../../core/widgets/option_pill.dart';
import '../../core/widgets/app_sheet.dart';

class DataSheetView extends GetView<DataSheetController> {
  const DataSheetView({super.key});
  @override
  Widget build(BuildContext context) => FlowScaffold(
    title: 'Map your data',
    body: Obx(() {
      controller.flow.revision.value;
      final c = controller,
          p = c.flow.p,
          colors = Theme.of(context).colorScheme;
      final adRows = AdListIndex(
        p.rows.length,
        adPositions: adPlacementsEnabled ? const [1, 3] : const [],
      );
      final primary = p.layers.where((l) => l.isCode).firstOrNull;
      final primaryColumn =
          p.headers.where((h) => primary?.text == '{$h}').firstOrNull;
      return LayoutBuilder(
        builder:
            (context, limits) => SingleChildScrollView(
              child: SizedBox(
                height: math.max(480, limits.maxHeight),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.isCodeGeneration
                                  ? '${p.rows.length} values'
                                  : '${p.rows.length} recipients',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Undo data change',
                            onPressed: c.flow.undo,
                            icon: const AppIcon('undo'),
                          ),
                          IconButton(
                            tooltip: 'Clear data',
                            onPressed: p.headers.isEmpty ? null : c.clearData,
                            icon: const AppIcon('delete'),
                          ),
                          if (!p.isCodeGeneration)
                            IconButton(
                              tooltip: 'Import Excel, CSV or TSV',
                              onPressed: c.busy.value ? null : c.import,
                              icon: const AppIcon('download'),
                            ),
                        ],
                      ),
                    ),
                    if (p.isCodeGeneration)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: SizedBox(
                          height:
                              80 +
                              (MediaQuery.textScalerOf(context).scale(12) / 12 -
                                          1)
                                      .clamp(0, 2) *
                                  24,
                          child: Row(
                            children: [
                              Expanded(
                                child: BentoQuickAction(
                                  icon: 'upload',
                                  label: 'Upload',
                                  selected: true,
                                  onTap: c.busy.value ? null : c.import,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: BentoQuickAction(
                                  icon: 'text',
                                  label: 'Text',
                                  onTap:
                                      c.busy.value
                                          ? null
                                          : () => openCodeSource(c, 'paste'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: BentoQuickAction(
                                  icon: 'add',
                                  label: 'Sequence',
                                  onTap:
                                      c.busy.value
                                          ? null
                                          : () => openCodeSource(c, 'sequence'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      SizedBox(
                        height: 48,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          children: [
                            if (p.isCodeGeneration) ...[
                              FilledButton.tonalIcon(
                                onPressed: c.busy.value ? null : c.import,
                                icon: const AppIcon('download', size: 18),
                                label: const Text('Upload'),
                              ),
                              const SizedBox(width: 8),
                            ],
                            TextButton.icon(
                              onPressed:
                                  c.busy.value
                                      ? null
                                      : () => openCodeSource(c, 'paste'),
                              icon: const AppIcon('text', size: 18),
                              label: Text(
                                p.isCodeGeneration ? 'Paste' : 'Paste list',
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed:
                                  c.busy.value
                                      ? null
                                      : () => openCodeSource(c, 'sequence'),
                              icon: const AppIcon('add', size: 18),
                              label: Text(
                                p.isCodeGeneration
                                    ? 'Sequence'
                                    : 'Auto sequence',
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (c.busy.value) const LinearProgressIndicator(),
                    if (p.headers.isNotEmpty) ...[
                      if (p.isCodeGeneration)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: DropdownButtonFormField<String>(
                            icon: const AppIcon('down', size: 18),
                            isExpanded: true,
                            key: ValueKey(
                              'primary-${p.headers.join()}-${p.layers.where((l) => l.isCode).firstOrNull?.text}',
                            ),
                            initialValue: primaryColumn,
                            decoration: const InputDecoration(
                              labelText: 'Primary code column',
                            ),
                            hint: const Text(
                              'Choose the data encoded in each code',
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
                                p.layers.any((l) => l.isCode)
                                    ? (value) => c.flow.change(() {
                                      final layer = p.layers.firstWhere(
                                        (l) => l.isCode,
                                      );
                                      layer.text = '{$value}';
                                    })
                                    : null,
                          ),
                        )
                      else ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: DropdownButtonFormField<String>(
                            icon: const AppIcon('down', size: 18),
                            key: ValueKey(
                              'pairing-${p.pairing}-${p.headers.join()}',
                            ),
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
                                (v) => c.flow.change(() => p.pairing = v!),
                          ),
                        ),
                        if (!p.isCodeGeneration && p.pairing == 'match')
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: DropdownButtonFormField<String>(
                              icon: const AppIcon('down', size: 18),
                              key: ValueKey(p.headers.join()),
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
                                  (v) =>
                                      c.flow.change(() => p.matchColumn = v!),
                            ),
                          ),
                      ],
                      SizedBox(
                        height: 56,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                          children: [
                            for (final h in p.headers)
                              OptionPill(
                                label: h,
                                selected: c.activeColumn.value == h,
                                onTap: () => c.activeColumn.value = h,
                                compact: true,
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                !p.isCodeGeneration &&
                                        c.mappedColumns.contains(
                                          c.activeColumn.value,
                                        )
                                    ? '${c.activeColumn.value} · used in design'
                                    : c.activeColumn.value,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (!p.isCodeGeneration)
                              TextButton(
                                onPressed:
                                    c.activeColumn.isEmpty
                                        ? null
                                        : () =>
                                            c.mapColumn(c.activeColumn.value),
                                child: Text(
                                  p.isCodeGeneration
                                      ? 'Add text'
                                      : 'Use in design',
                                ),
                              ),
                            IconButton(
                              tooltip: 'Edit column',
                              onPressed:
                                  c.activeColumn.isEmpty
                                      ? null
                                      : () =>
                                          c.manageColumn(c.activeColumn.value),
                              icon: const AppIcon('more', size: 18),
                            ),
                          ],
                        ),
                      ),
                    ],
                    Expanded(
                      child:
                          p.headers.isEmpty
                              ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const AppIcon('file', size: 50),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'Add a fresh spreadsheet or start manually',
                                    ),
                                    const SizedBox(height: 12),
                                    FilledButton(
                                      onPressed: c.import,
                                      child: const Text(
                                        'Import .xlsx, .csv or .tsv',
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: c.row,
                                      child: const Text(
                                        'Start with a blank row',
                                      ),
                                    ),
                                  ],
                                ),
                              )
                              : LayoutBuilder(
                                builder:
                                    (context, box) => SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: SizedBox(
                                        width: math.max(
                                          box.maxWidth,
                                          96 + p.headers.length * 160.0,
                                        ),
                                        child: Column(
                                          children: [
                                            Container(
                                              color:
                                                  colors
                                                      .surfaceContainerHighest,
                                              child: Row(
                                                children: [
                                                  const SizedBox(
                                                    width: 96,
                                                    height: 44,
                                                    child: Center(
                                                      child: Text(
                                                        'Use / delete',
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  for (final h in p.headers)
                                                    InkWell(
                                                      onTap:
                                                          () =>
                                                              c
                                                                  .activeColumn
                                                                  .value = h,
                                                      onLongPress:
                                                          () =>
                                                              c.manageColumn(h),
                                                      child: Container(
                                                        width: 160,
                                                        height: 44,
                                                        padding:
                                                            const EdgeInsets.all(
                                                              12,
                                                            ),
                                                        color:
                                                            c.activeColumn.value ==
                                                                    h
                                                                ? colors
                                                                    .primaryContainer
                                                                : null,
                                                        child: Text(
                                                          h,
                                                          style:
                                                              const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                            Expanded(
                                              child: ListView.builder(
                                                itemCount: adRows.count,
                                                itemBuilder: (_, position) {
                                                  if (adRows.isAd(position)) {
                                                    return Align(
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      child: SizedBox(
                                                        width:
                                                            MediaQuery.sizeOf(
                                                              context,
                                                            ).width -
                                                            24,
                                                        child: SponsoredCard(
                                                          key: ValueKey(
                                                            'data-${p.id}-$position',
                                                          ),
                                                          placement:
                                                              'data-${p.id}-$position',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                  final i = adRows.dataIndex(
                                                    position,
                                                  );
                                                  final row = p.rows[i];
                                                  return Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          SizedBox(
                                                            width: 96,
                                                            child: Row(
                                                              children: [
                                                                Checkbox(
                                                                  value:
                                                                      row.enabled,
                                                                  onChanged:
                                                                      (v) => c
                                                                          .flow
                                                                          .change(
                                                                            () =>
                                                                                row.enabled = v!,
                                                                          ),
                                                                ),
                                                                IconButton(
                                                                  tooltip:
                                                                      'Delete row ${i + 1}',
                                                                  constraints:
                                                                      const BoxConstraints(
                                                                        minWidth:
                                                                            32,
                                                                        minHeight:
                                                                            40,
                                                                      ),
                                                                  padding:
                                                                      EdgeInsets
                                                                          .zero,
                                                                  onPressed:
                                                                      () => c
                                                                          .deleteRow(
                                                                            row,
                                                                          ),
                                                                  icon:
                                                                      const AppIcon(
                                                                        'delete',
                                                                        size:
                                                                            17,
                                                                      ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          for (final h
                                                              in p.headers)
                                                            InkWell(
                                                              onTap:
                                                                  () => c.edit(
                                                                    row,
                                                                    h,
                                                                  ),
                                                              child: Container(
                                                                width: 160,
                                                                height: 48,
                                                                alignment:
                                                                    Alignment
                                                                        .centerLeft,
                                                                padding:
                                                                    const EdgeInsets.symmetric(
                                                                      horizontal:
                                                                          12,
                                                                    ),
                                                                decoration: BoxDecoration(
                                                                  border: Border(
                                                                    bottom: BorderSide(
                                                                      color:
                                                                          colors
                                                                              .outlineVariant,
                                                                    ),
                                                                  ),
                                                                ),
                                                                child: Tooltip(
                                                                  message:
                                                                      c.codeErrors[row.id]
                                                                          ?.join(
                                                                            ' ',
                                                                          ) ??
                                                                      '',
                                                                  child: Text(
                                                                    row.cells[h] ??
                                                                        '',
                                                                    maxLines: 1,
                                                                    overflow:
                                                                        TextOverflow
                                                                            .ellipsis,
                                                                    style: TextStyle(
                                                                      color:
                                                                          c.codeErrors.containsKey(row.id)
                                                                              ? colors.error
                                                                              : null,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                      if (c.codeErrors[row.id]
                                                          case final errors?)
                                                        Padding(
                                                          padding:
                                                              const EdgeInsets.fromLTRB(
                                                                12,
                                                                0,
                                                                12,
                                                                8,
                                                              ),
                                                          child: Text(
                                                            'Row ${i + 1}: ${errors.join(' ')}',
                                                            style: TextStyle(
                                                              color:
                                                                  colors.error,
                                                              fontSize: 12,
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
                    Row(
                      children: [
                        const SizedBox(width: 12),
                        TextButton(
                          onPressed: c.row,
                          child: const Text('+ Row'),
                        ),
                        TextButton(
                          onPressed: c.column,
                          child: const Text('+ Column'),
                        ),
                        const Spacer(),
                        if (c.issues.isNotEmpty)
                          TextButton(
                            onPressed: () => _issues(context),
                            child: Text('${c.issues.length} data checks'),
                          ),
                        const SizedBox(width: 12),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      );
    }),
    bottom: Padding(
      padding: const EdgeInsets.all(12),
      child: Obx(() {
        controller.flow.revision.value;
        return SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed:
                controller.flow.p.activeRows.isEmpty
                    ? null
                    : () => controller.flow.go(
                      controller.flow.p.isCodeGeneration ? 3 : 2,
                    ),
            child: Text(
              controller.flow.p.isCodeGeneration
                  ? 'Next: Preview'
                  : 'Next: Design',
            ),
          ),
        );
      }),
    ),
  );
  void _issues(BuildContext context) {
    showAppSheet(
      'Data checks',
      Obx(() {
        controller.flow.revision.value;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final issue in controller.issues)
              ListTile(
                title: Text(issue.$2, style: const TextStyle(fontSize: 12)),
                subtitle: Text(issue.$1),
                trailing: TextButton(
                  onPressed:
                      () => controller.flow.change(
                        () => controller.flow.p.ignoredIssues.add(issue.$2),
                      ),
                  child: const Text('Ignore'),
                ),
              ),
          ],
        );
      }),
    );
  }
}
