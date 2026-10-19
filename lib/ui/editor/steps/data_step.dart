import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../bloc/data_import/data_import_controller.dart';
import '../../../bloc/project/project_controller.dart';
import '../../../data/models/health_check_result.dart';

class DataStep extends GetView<ProjectController> {
  const DataStep({super.key});

  @override
  Widget build(BuildContext context) {
    final importController = Get.find<DataImportController>();
    return Obx(() {
      final workbook = controller.workbook.value;
      final health = controller.healthCheck();
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Turn spreadsheet rows into images',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Each non-empty row generates one image. Add column variables to the master in Design, then position them once for the entire batch. Excel files must use .xlsx format.',
          ),
          const SizedBox(height: 16),
          if (controller.importError.value != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                controller.importError.value!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed:
                    controller.importing.value
                        ? null
                        : importController.pickAndPreview,
                icon: const Icon(Icons.upload_file, size: 36),
                label: Text(
                  controller.importing.value
                      ? 'Reading files…'
                      : 'Import Excel / CSV / TSV',
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => showAddDataRow(context),
                icon: const Icon(Icons.add, size: 36),
                label: const Text('Add Row'),
              ),
              Chip(
                avatar: const Icon(Icons.table_rows, size: 16),
                label: Text(
                  '${controller.value.rows.length} rows (${controller.activeRows.length} active)',
                ),
              ),
            ],
          ),
          if (workbook != null) ...[
            const SizedBox(height: 16),
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.preview_outlined),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Import preview',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 16,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 260,
                          child: DropdownButton<int>(
                            isExpanded: true,
                            value: controller.selectedSheetIndex.value,
                            items: [
                              for (var i = 0; i < workbook.sheets.length; i++)
                                DropdownMenuItem(
                                  value: i,
                                  child: Text(
                                    workbook.sheets[i].name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                controller.selectedSheetIndex.value = value;
                                controller.headerRow.value = 0;
                              }
                            },
                          ),
                        ),
                        SizedBox(
                          width: 170,
                          child: TextFormField(
                            key: ValueKey(controller.selectedSheetIndex.value),
                            initialValue: '${controller.headerRow.value + 1}',
                            decoration: const InputDecoration(
                              labelText: 'Header Row (1-indexed)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            keyboardType: TextInputType.number,
                            onChanged: (value) {
                              controller
                                  .headerRow
                                  .value = ((int.tryParse(value) ?? 1) - 1)
                                  .clamp(0, 999);
                            },
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () {
                            if (!importController.commit()) return;
                            Get.snackbar(
                              'Imported Data',
                              '${controller.value.rows.length} rows ready • ${controller.activeRows.length} images will be generated',
                              snackPosition: SnackPosition.BOTTOM,
                            );
                          },
                          icon: const Icon(Icons.check),
                          label: const Text('Confirm & Use Data'),
                        ),
                      ],
                    ),
                    if (workbook.sheets.length > 1)
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: controller.importAllSheets.value,
                        title: const Text('Combine all files and worksheets'),
                        subtitle: const Text(
                          'Use this header row in every sheet. Columns are merged by name; missing values stay blank.',
                        ),
                        onChanged:
                            (value) => controller.importAllSheets.value = value,
                      ),
                    const Text(
                      'Import replaces the current data and resets page-specific edits. Master artwork is kept.',
                    ),
                    const SizedBox(height: 14),
                    const _PreviewTable(),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          _HealthCard(health: health),
          const SizedBox(height: 16),
          _DataTable(),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed:
                controller.canDesign
                    ? () => controller.setStep(ProjectStep.design)
                    : () {
                      if (!controller.hasBackgrounds) {
                        Get.snackbar(
                          'Background Image Required',
                          'Please upload at least one background image in the Images tab.',
                          snackPosition: SnackPosition.BOTTOM,
                        );
                      } else {
                        Get.snackbar(
                          'Data Required',
                          'Please import or enter recipient data to proceed to Design.',
                          snackPosition: SnackPosition.BOTTOM,
                        );
                      }
                    },
            icon: const Icon(Icons.arrow_forward),
            label: const Text('Design images'),
          ),
        ],
      );
    });
  }
}

class _PreviewTable extends GetView<ProjectController> {
  const _PreviewTable();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final book = controller.workbook.value;
      if (book == null || book.sheets.isEmpty) {
        return const SizedBox.shrink();
      }
      final sheet = book.sheets[controller.selectedSheetIndex.value];
      final headerIdx = controller.headerRow.value;
      final headers = sheet.headersAt(headerIdx);
      final previewRows = sheet.rows.skip(headerIdx + 1).take(8).toList();
      final maxCols = headers.length;
      if (maxCols == 0) {
        return const Text('No header at this row. Choose another header row.');
      }

      return Container(
        decoration: BoxDecoration(
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStatePropertyAll(
              Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
            columns: [
              for (var i = 0; i < maxCols; i++)
                DataColumn(
                  label: Text(
                    headers[i],
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
            ],
            rows: [
              for (var rIdx = 0; rIdx < previewRows.length; rIdx++)
                DataRow(
                  cells: [
                    for (var cIdx = 0; cIdx < maxCols; cIdx++)
                      DataCell(
                        Text(
                          cIdx < previewRows[rIdx].length
                              ? previewRows[rIdx][cIdx]
                              : '',
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      );
    });
  }
}

class _HealthCard extends GetView<ProjectController> {
  const _HealthCard({required this.health});

  final HealthCheckResult health;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(
                  health.hasErrors
                      ? Icons.error_outline
                      : health.hasWarnings
                      ? Icons.warning_amber
                      : Icons.check_circle_outline,
                  color:
                      health.hasErrors
                          ? Colors.red
                          : health.hasWarnings
                          ? Colors.orange
                          : Colors.green,
                ),
                const SizedBox(width: 10),
                Text(
                  'Data Health Check',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (controller.ignoredIssues.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => controller.ignoredIssues.clear(),
                    icon: const Icon(Icons.restore, size: 16),
                    label: Text(
                      'Reset ${controller.ignoredIssues.length} ignored',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (health.issues.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: const [
                    Icon(Icons.check, color: Colors.green, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'No blank cells, duplicates or missing columns found.',
                      ),
                    ),
                  ],
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: health.issues.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final issue = health.issues[index];
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      issue.severity == HealthSeverity.error
                          ? Icons.error_outline
                          : issue.severity == HealthSeverity.warning
                          ? Icons.warning_amber
                          : Icons.info_outline,
                      color:
                          issue.severity == HealthSeverity.error
                              ? Colors.red
                              : issue.severity == HealthSeverity.warning
                              ? Colors.orange
                              : Colors.blue,
                    ),
                    title: Text(
                      issue.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(issue.description),
                    trailing: Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton.tonal(
                          onPressed: () => _handleFix(context, issue),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('Fix'),
                        ),
                        if (issue.rowIndex != null)
                          OutlinedButton(
                            onPressed: () {
                              controller.toggleSkipRow(issue.rowIndex!, true);
                              Get.snackbar(
                                'Row Skipped',
                                'Row ${issue.rowIndex! + 1} has been skipped from generation.',
                                snackPosition: SnackPosition.BOTTOM,
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Text('Skip'),
                          ),
                        TextButton(
                          onPressed: () => controller.ignoreIssue(issue.key),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('Ignore'),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  void _handleFix(BuildContext context, HealthIssue issue) {
    if (issue.title == 'Blank cell' &&
        issue.rowIndex != null &&
        issue.column != null) {
      final textController = TextEditingController();
      Get.dialog<void>(
        AlertDialog(
          title: Text('Fix Blank Cell: ${issue.column}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Enter the missing value for Row ${issue.rowIndex! + 1} (${issue.column}):',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: textController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: issue.column,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: Get.back, child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (textController.text.trim().isNotEmpty) {
                  controller.updateCell(
                    issue.rowIndex!,
                    issue.column!,
                    textController.text.trim(),
                  );
                  Get.back();
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      );
    } else if (issue.title == 'Duplicate name' &&
        issue.rowIndex != null &&
        issue.column != null) {
      final currentVal =
          controller.value.rows[issue.rowIndex!].values[issue.column!] ?? '';
      final textController = TextEditingController(text: currentVal);
      Get.dialog<void>(
        AlertDialog(
          title: Text('Edit Duplicate: Row ${issue.rowIndex! + 1}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Change this name to make it unique:'),
              const SizedBox(height: 12),
              TextField(
                controller: textController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: issue.column,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: Get.back, child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                controller.updateCell(
                  issue.rowIndex!,
                  issue.column!,
                  textController.text.trim(),
                );
                Get.back();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      );
    } else if (issue.title == 'Unused column' && issue.column != null) {
      controller.addText('{${issue.column}}');
      Get.snackbar(
        'Column Placed',
        'Added {${issue.column}} to the certificate canvas.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } else if (issue.title == 'Missing column' && issue.column != null) {
      Get.dialog<void>(
        AlertDialog(
          title: Text('Missing Column: ${issue.column}'),
          content: Text(
            'The template expects "{${issue.column}}", but this column is missing in the data table.\n\nWould you like to add "${issue.column}" to all data rows?',
          ),
          actions: [
            TextButton(onPressed: Get.back, child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                controller.addColumn(issue.column!);
                Get.back();
                Get.snackbar(
                  'Column Added',
                  'Added column "${issue.column}" to data table.',
                  snackPosition: SnackPosition.BOTTOM,
                );
              },
              child: const Text('Add Column to Data'),
            ),
          ],
        ),
      );
    }
  }
}

class _DataTable extends GetView<ProjectController> {
  const _DataTable();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final rows = controller.value.rows;
      final headers = controller.headers;
      if (rows.isEmpty || headers.isEmpty) {
        return const Card(
          child: Padding(
            padding: EdgeInsets.all(40),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.table_chart_outlined,
                    size: 48,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'No data imported yet',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Import an Excel, CSV, or TSV file to populate certificates with recipient data.',
                  ),
                ],
              ),
            ),
          ),
        );
      }
      return Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  Text(
                    'Image data',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Edit a cell and press Done to save. Skip excludes a row.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStatePropertyAll(
                    Theme.of(context).colorScheme.surfaceContainerHighest,
                  ),
                  columns: [
                    const DataColumn(label: Text('Row #')),
                    const DataColumn(label: Text('Skip')),
                    for (final header in headers)
                      DataColumn(
                        label: Text(
                          header,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    const DataColumn(label: Text('Actions')),
                  ],
                  rows: [
                    for (var rowIndex = 0; rowIndex < rows.length; rowIndex++)
                      DataRow(
                        color: WidgetStateProperty.resolveWith((states) {
                          if (rows[rowIndex].skipped) {
                            return Colors.grey.withValues(alpha: .15);
                          }
                          return null;
                        }),
                        cells: [
                          DataCell(Text('${rowIndex + 1}')),
                          DataCell(
                            Checkbox(
                              value: rows[rowIndex].skipped,
                              onChanged:
                                  (value) => controller.toggleSkipRow(
                                    rowIndex,
                                    value ?? false,
                                  ),
                            ),
                          ),
                          for (final header in headers)
                            DataCell(
                              SizedBox(
                                width: 160,
                                child: TextFormField(
                                  key: ValueKey(
                                    '${rowIndex}_${header}_${rows[rowIndex].values[header]}',
                                  ),
                                  initialValue:
                                      rows[rowIndex].values[header] ?? '',
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                      vertical: 6,
                                      horizontal: 4,
                                    ),
                                  ),
                                  onFieldSubmitted:
                                      (value) => controller.updateCell(
                                        rowIndex,
                                        header,
                                        value,
                                      ),
                                ),
                              ),
                            ),
                          DataCell(
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.red,
                                size: 20,
                              ),
                              tooltip: 'Delete Row',
                              onPressed: () => controller.deleteRow(rowIndex),
                            ),
                          ),
                        ],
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

Future<void> showAddDataRow(BuildContext context) {
  final project = Get.find<ProjectController>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder:
        (_) => _AddDataRowForm(
          headers: project.headers.isEmpty ? const ['Name'] : project.headers,
        ),
  );
}

class _AddDataRowForm extends StatefulWidget {
  const _AddDataRowForm({required this.headers});
  final List<String> headers;
  @override
  State<_AddDataRowForm> createState() => _AddDataRowFormState();
}

class _AddDataRowFormState extends State<_AddDataRowForm> {
  late final fields = {
    for (final header in widget.headers) header: TextEditingController(),
  };
  String? error;
  @override
  void dispose() {
    for (final controller in fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .75,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add a data row',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              for (final entry in fields.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: entry.value,
                    decoration: InputDecoration(labelText: entry.key),
                    textInputAction: TextInputAction.next,
                  ),
                ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {
                  if (fields.values.every(
                    (field) => field.text.trim().isEmpty,
                  )) {
                    setState(() => error = 'Enter at least one value.');
                    return;
                  }
                  Get.find<ProjectController>().addDataRow({
                    for (final entry in fields.entries)
                      entry.key: entry.value.text,
                  });
                  Navigator.of(context).pop();
                },
                icon: const Icon(Icons.add, size: 32),
                label: const Text('Add row'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
