import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../bloc/export/export_controller.dart';
import '../../../bloc/project/project_controller.dart';
import '../../../data/models/export_options.dart';
import '../../../render/certificate_painter.dart';

class ExportStep extends GetView<ProjectController> {
  const ExportStep({super.key});

  @override
  Widget build(BuildContext context) {
    final export = Get.find<ExportController>();
    return Obx(() {
      final rows = controller.activeRows;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!controller.canDesign)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(Icons.file_download_outlined, size: 64),
                    const SizedBox(height: 12),
                    Text(
                      controller.hasBackgrounds
                          ? 'Add data rows to export images.'
                          : 'Add a master image before exporting.',
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed:
                          () => controller.setStep(
                            controller.hasBackgrounds
                                ? ProjectStep.data
                                : ProjectStep.images,
                          ),
                      icon: const Icon(Icons.add, size: 36),
                      label: Text(
                        controller.hasBackgrounds
                            ? 'Add data'
                            : 'Add master image',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          _ExportToolbar(export: export),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('There are no pages to export.')),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final columns =
                    width > 1080
                        ? 4
                        : width > 760
                        ? 3
                        : width > 480
                        ? 2
                        : 1;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: rows.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.2,
                  ),
                  itemBuilder:
                      (context, index) =>
                          _ExportThumb(index: index, export: export),
                );
              },
            ),
          const SizedBox(height: 18),
          _ExportOptions(export: export),
        ],
      );
    });
  }
}

class _ExportToolbar extends StatelessWidget {
  const _ExportToolbar({required this.export});

  final ExportController export;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed:
              () => export.selectedPages.assignAll(
                List.generate(
                  export.projectController.activeRows.length,
                  (index) => index,
                ),
              ),
          icon: const Icon(Icons.select_all),
          label: const Text('Select all'),
        ),
        OutlinedButton.icon(
          onPressed: export.selectedPages.clear,
          icon: const Icon(Icons.check_box_outline_blank),
          label: const Text('Clear'),
        ),
        Text(
          export.selectedPages.isEmpty
              ? 'All pages will export'
              : '${export.selectedPages.length} selected',
        ),
      ],
    );
  }
}

class _ExportThumb extends GetView<ProjectController> {
  const _ExportThumb({required this.index, required this.export});

  final int index;
  final ExportController export;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final selected = export.selectedPages.contains(index);
      final row = controller.activeRows[index];
      return Card(
        child: InkWell(
          onTap: () {
            controller.selectPage(index);
            controller.setStep(ProjectStep.design);
          },
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: CustomPaint(
                          painter: CertificatePainter(
                            project: controller.value,
                            pageIndex: index,
                            images: controller.images,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Checkbox(
                        value: selected,
                        onChanged:
                            (value) => export.togglePage(index, value ?? false),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.values['Name'] ?? 'Page ${index + 1}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (index == 0) const _TinyBadge('Master'),
                    if (controller.value.pageOverrides[index]?.isNotEmpty ??
                        false)
                      const _TinyBadge('Edited', amber: true),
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

class _ExportOptions extends StatelessWidget {
  const _ExportOptions({required this.export});

  final ExportController export;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final options = export.options.value;
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Export options',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  SegmentedButton<ExportFormat>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ExportFormat.pdf,
                        label: Text('PDF'),
                      ),
                      ButtonSegment(
                        value: ExportFormat.jpg,
                        label: Text('JPG'),
                      ),
                      ButtonSegment(
                        value: ExportFormat.png,
                        label: Text('PNG'),
                      ),
                    ],
                    selected: {options.format},
                    onSelectionChanged:
                        (value) => export.updateOptions(
                          options.copyWith(format: value.first),
                        ),
                  ),
                  DropdownButton<int>(
                    value: options.dpi,
                    items: const [
                      DropdownMenuItem(value: 150, child: Text('150 DPI')),
                      DropdownMenuItem(value: 300, child: Text('300 DPI')),
                      DropdownMenuItem(value: 600, child: Text('600 DPI')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        export.updateOptions(options.copyWith(dpi: value));
                      }
                    },
                  ),
                ],
              ),
              Row(
                children: [
                  const Text('Quality'),
                  Expanded(
                    child: Slider(
                      value: options.quality.toDouble(),
                      min: 40,
                      max: 100,
                      divisions: 60,
                      label: '${options.quality}',
                      onChanged:
                          (value) => export.updateOptions(
                            options.copyWith(quality: value.round()),
                          ),
                    ),
                  ),
                  Text('${options.quality}%'),
                ],
              ),
              TextFormField(
                initialValue: options.filenamePattern,
                decoration: const InputDecoration(
                  labelText: 'Filename pattern',
                  helperText:
                      'Use {project}, {Name}, {CertID}, {#}. Duplicates become name_2.',
                ),
                onChanged:
                    (value) => export.updateOptions(
                      options.copyWith(filenamePattern: value),
                    ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  FilterChip(
                    selected: options.onePdfPerCertificate,
                    label: const Text('One PDF per certificate'),
                    onSelected:
                        (value) => export.updateOptions(
                          options.copyWith(onePdfPerCertificate: value),
                        ),
                  ),
                  FilterChip(
                    selected: options.zipBundle,
                    label: const Text('ZIP bundle'),
                    onSelected:
                        (value) => export.updateOptions(
                          options.copyWith(zipBundle: value),
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (export.exporting.value) ...[
                LinearProgressIndicator(value: export.progress.value.fraction),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Exporting ${export.progress.value.done} of ${export.progress.value.total}',
                      ),
                    ),
                    TextButton(
                      onPressed: export.cancel,
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              ] else
                FilledButton.icon(
                  onPressed:
                      export.projectController.canDesign ? export.export : null,
                  icon: const Icon(Icons.download),
                  label: Text(
                    'Generate ${export.selectedPages.isEmpty ? export.projectController.activeRows.length : export.selectedPages.length} images',
                  ),
                ),
              if (export.result.value != null) ...[
                const Divider(height: 24),
                Text(
                  export.result.value!.cancelled
                      ? 'Export cancelled'
                      : export.result.value!.failures.isNotEmpty
                      ? 'Export finished with errors'
                      : 'Export complete',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                SelectableText(export.outputSummary()),
                if (export.result.value!.failures.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Failures',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  for (final failure in export.result.value!.failures)
                    Text(failure),
                ],
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: export.shareFirst,
                  icon: const Icon(Icons.share),
                  label: const Text('Share or save'),
                ),
              ],
            ],
          ),
        ),
      );
    });
  }
}

class _TinyBadge extends StatelessWidget {
  const _TinyBadge(this.text, {this.amber = false});

  final String text;
  final bool amber;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: amber ? const Color(0xFFD97706) : Colors.black,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 10),
      ),
    );
  }
}
