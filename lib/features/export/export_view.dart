import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'export_controller.dart';
import '../../core/widgets/flow_scaffold.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/theme/app_theme.dart';

class ExportView extends GetView<ExportController> {
  const ExportView({super.key});
  @override
  Widget build(BuildContext context) => FlowScaffold(
    title: 'Export your images',
    body: Obx(() {
      controller.revision.value;
      final s = controller.settings;
      final result = controller.result.value;
      if (controller.busy.value) {
        return Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppIcon('download', size: 56, color: AppTheme.teal),
                  const SizedBox(height: 24),
                  Text(
                    'Exporting ${controller.done.value} of ${controller.total.value}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  LinearProgressIndicator(
                    value:
                        controller.total.value == 0
                            ? 0
                            : controller.done.value / controller.total.value,
                  ),
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: () => controller.service.cancelled = true,
                    child: const Text('Cancel export'),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (result != null) ...[
            if (result.warning != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  result.warning!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.highlight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.cancelled
                        ? 'Export cancelled'
                        : '${result.files.length} output file${result.files.length == 1 ? '' : 's'} ready',
                    style: const TextStyle(
                      color: AppTheme.ink,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    result.directory,
                    style: const TextStyle(color: AppTheme.ink, fontSize: 11),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    children: [
                      FilledButton(
                        onPressed:
                            result.files.isEmpty ? null : controller.share,
                        child: const Text('Share / Save'),
                      ),
                      TextButton(
                        onPressed: controller.printPdf,
                        child: const Text('Print PDF'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (result.failed.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                '${result.failed.length} pages failed',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              for (final entry in result.failed.entries)
                Text(
                  '${controller.flow.p.rows.where((r) => r.id == entry.key).firstOrNull?.cells.values.firstOrNull ?? entry.key}: ${entry.value}',
                  style: const TextStyle(fontSize: 12),
                ),
              TextButton(
                onPressed: () => controller.run(retry: true),
                child: const Text('Retry failed'),
              ),
            ],
            const SizedBox(height: 24),
          ],
          Text(
            'Choose a format',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry
                  in {
                    'pdf': 'PDF · combined',
                    'pdf-single': 'PDF · per recipient',
                    'jpg': 'JPG',
                    'png': 'PNG',
                  }.entries)
                ChoiceChip(
                  label: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(entry.value),
                  ),
                  selected: s.format == entry.key,
                  onSelected:
                      (_) => controller.change(() => s.format = entry.key),
                ),
            ],
          ),
          const SizedBox(height: 24),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Only selected pages'),
            subtitle: Text('${controller.flow.selectedPages.length} selected'),
            value: s.selected,
            onChanged: (v) => controller.change(() => s.selected = v),
          ),
          DropdownButtonFormField<String>(
            initialValue: s.paper,
            decoration: const InputDecoration(labelText: 'Print size'),
            items:
                ['Original', 'A4 landscape', 'A4 portrait', 'Letter']
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
            onChanged: (v) => controller.change(() => s.paper = v!),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            initialValue: s.dpi,
            decoration: const InputDecoration(labelText: 'Resolution (DPI)'),
            items:
                [150, 300, 600]
                    .map(
                      (v) => DropdownMenuItem(value: v, child: Text('$v DPI')),
                    )
                    .toList(),
            onChanged: (v) => controller.change(() => s.dpi = v!),
          ),
          if (s.format == 'jpg') ...[
            const SizedBox(height: 12),
            Text('JPG quality: ${s.quality}%'),
            Slider(
              value: s.quality.toDouble(),
              min: 30,
              max: 100,
              onChanged: (v) => controller.change(() => s.quality = v.round()),
            ),
          ],
          const SizedBox(height: 16),
          TextFormField(
            initialValue: s.filename,
            decoration: const InputDecoration(
              labelText: 'Filename pattern',
              helperText: 'Use {project}, {Name}, {#} or any column',
            ),
            onChanged: (v) => s.filename = v,
          ),
          if (controller.flow.p.sourceName.isNotEmpty)
            TextButton(
              onPressed:
                  () => controller.change(
                    () =>
                        s.filename =
                            '${controller.flow.p.sourceName.replaceFirst(RegExp(r"\.[^.]+$"), "")}_{#}',
                  ),
              child: const Text('Use spreadsheet filename'),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Bundle files in a ZIP'),
            value: s.zip,
            onChanged: (v) => controller.change(() => s.zip = v),
          ),
          const SizedBox(height: 12),
          const Text(
            'Combined PDFs are split into volumes of 150 pages.',
            style: TextStyle(color: AppTheme.muted, fontSize: 12),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => controller.run(),
            child: const Text('Generate files'),
          ),
        ],
      );
    }),
    bottom: Obx(
      () =>
          controller.busy.value
              ? Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Exporting ${controller.done.value} of ${controller.total.value}',
                      ),
                    ),
                    TextButton(
                      onPressed: () => controller.service.cancelled = true,
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              )
              : const SizedBox.shrink(),
    ),
  );
}
