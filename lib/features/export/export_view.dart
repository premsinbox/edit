import '../../core/widgets/bento_widgets.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'export_controller.dart';
import '../../core/widgets/flow_scaffold.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/option_pill.dart';
import 'page_picker.dart';
import 'code_page_picker.dart';
import '../ads/ad_placements.dart';
import '../ads/ads_service.dart';
import 'output_options.dart';
import '../preview/generation_history.dart';
import '../../data/services/export_share_service.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/utils/output_names.dart';
import '../../data/services/export_service.dart';

class ExportView extends GetView<ExportController> {
  const ExportView({super.key});
  String _failure(ExportController c, MapEntry<String, String> entry) =>
      '${c.flow.p.rows.where((r) => r.id == entry.key).firstOrNull?.cells.values.firstOrNull ?? 'Page'}: ${entry.value}';
  Future<void> choosePages() async {
    final project = controller.flow.p;
    final ids =
        project.isCodeGeneration && controller.destination.value == 'printing'
            ? await openCodePagePicker(
              project,
              controller.flow.selectedPages.toSet(),
            )
            : await openPagePicker(
              project.activeRows,
              controller.flow.selectedPages.toSet(),
            );
    if (ids == null ||
        controller.isClosed ||
        !identical(controller.flow.project.value, project)) {
      return;
    }
    controller.flow.selectedPages.assignAll(ids);
    controller.change(() => controller.settings.selected = true);
  }

  Widget section(BuildContext context, String title, List<Widget> children) =>
      Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      );
  @override
  Widget build(BuildContext context) => FlowScaffold(
    title: 'Export your images',
    body: Obx(() {
      controller.revision.value;
      controller.flow.revision.value;
      final c = controller,
          s = c.settings,
          result = c.result.value,
          colors = Theme.of(context).colorScheme;
      if (c.busy.value) {
        return Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppIcon('download', size: 48),
                  const SizedBox(height: 20),
                  Text(
                    'Creating ${c.done.value} of ${c.total.value}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(c.flow.exportStage.value, textAlign: TextAlign.center),
                  const SizedBox(height: 20),
                  LinearProgressIndicator(
                    value:
                        c.total.value == 0 || c.done.value == c.total.value
                            ? null
                            : c.done.value / c.total.value,
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: c.cancelling.value ? null : c.cancel,
                    child: Text(
                      c.cancelling.value ? 'Cancelling…' : 'Cancel export',
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      if (result != null) {
        final available = result.files.isNotEmpty;
        final working = c.saving.value || c.sharing.value || c.printing.value;
        final formats = result.files
            .map((f) => f.split('.').last.toUpperCase())
            .toSet()
            .join(' / ');
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
          children: [
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color:
                      available
                          ? colors.primary.withValues(alpha: .1)
                          : colors.surfaceContainerLow,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: AppIcon(
                    result.cancelled
                        ? 'close'
                        : available
                        ? 'check'
                        : 'warning',
                    size: 28,
                    color: available ? colors.primary : colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              result.cancelled
                  ? 'Export cancelled'
                  : available
                  ? 'Output files ready'
                  : 'Some pages need attention',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              available
                  ? '${result.files.length} file${result.files.length == 1 ? '' : 's'} · $formats'
                  : 'Review the details below and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed:
                        !available || working || c.saved.value ? null : c.save,
                    icon: AppIcon(
                      c.saved.value ? 'check' : 'download',
                      size: 18,
                    ),
                    label: Text(
                      c.saving.value
                          ? 'Saving…'
                          : c.saved.value
                          ? 'Saved'
                          : 'Save',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Builder(
                    builder:
                        (buttonContext) => OutlinedButton.icon(
                          onPressed:
                              !available || working
                                  ? null
                                  : () {
                                    final box =
                                        buttonContext.findRenderObject()
                                            as RenderBox?;
                                    c.share(
                                      origin:
                                          box == null
                                              ? null
                                              : box.localToGlobal(Offset.zero) &
                                                  box.size,
                                    );
                                  },
                          icon: const AppIcon('share', size: 18),
                          label: Text(c.sharing.value ? 'Opening…' : 'Share'),
                        ),
                  ),
                ),
              ],
            ),
            if (available && c.flow.p.isCodeGeneration)
              TextButton.icon(
                onPressed: working ? null : c.printOutput,
                icon: const AppIcon('print'),
                label: Text(c.printing.value ? 'Preparing print…' : 'Print'),
              ),
            if (available && c.shareTargets.isNotEmpty) ...[
              const SizedBox(height: 28),
              Text('Share to', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final target in c.shareTargets)
                    _ShareShortcut(
                      target: target,
                      onTap: working ? null : () => c.share(target: target),
                    ),
                ],
              ),
            ],
            if (result.warning != null)
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Text(
                  result.warning!,
                  style: TextStyle(color: colors.error),
                ),
              ),
            if (result.failed.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                '${result.failed.length} pages could not be created',
                style: TextStyle(color: colors.error),
              ),
              for (final entry in result.failed.entries.take(3))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _failure(c, entry),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              if (result.failed.length > 3)
                TextButton(
                  onPressed:
                      () => showAppSheet(
                        'Export details',
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final entry in result.failed.entries)
                              ListTile(title: Text(_failure(c, entry))),
                          ],
                        ),
                      ),
                  child: const Text('View all details'),
                ),
              TextButton(
                onPressed: working ? null : () => c.run(retry: true),
                child: const Text('Retry failed pages'),
              ),
            ],
            const SizedBox(height: 20),
            if (!working)
              SponsoredCard(placement: 'export-ready-${c.flow.p.id}'),
            TextButton(
              onPressed: working ? null : c.exportAgain,
              child: const Text('Export again'),
            ),
          ],
        );
      }
      final pixels = ExportDimensions.pixels(c.flow.p, s);
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(
            'Export',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          BentoSegmented<String>(
            value: c.destination.value,
            options: const {'mobile': 'Mobile', 'printing': 'Printing'},
            icons: const {'mobile': 'mobile', 'printing': 'print'},
            onChanged: c.chooseDestination,
          ),
          const SizedBox(height: 16),
          Text(
            c.destination.value == 'mobile'
                ? 'Recommended for mobile'
                : 'Recommended for printing',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            c.flow.p.isCodeGeneration
                ? '${c.pageCount} codes · ${c.outputPageCount} ${s.format.startsWith('pdf') ? 'print pages' : 'files'}'
                : '${c.pageCount} pages ready to create',
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          section(context, 'Export as & pages', [
            Wrap(
              spacing: 4,
              runSpacing: 10,
              children: [
                for (final e
                    in {
                      'png': 'PNG',
                      'svg': 'SVG · vector',
                      'jpg': 'JPG',
                      'pdf': 'PDF · combined',
                      'pdf-single':
                          c.flow.p.isCodeGeneration
                              ? 'PDF · each sheet'
                              : 'PDF · per page',
                    }.entries)
                  OptionPill(
                    label: e.value,
                    selected: s.format == e.key,
                    onTap: () => c.change(() => s.format = e.key, triggerAd: true),
                    compact: true,
                  ),
              ],
            ),
            if (s.format == 'jpg') ...[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Image quality · ${s.quality}%',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    s.quality >= 95
                        ? 'Ultra high'
                        : s.quality >= 85
                        ? 'High'
                        : 'Balanced',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Slider(
                value: s.quality.toDouble(),
                min: 50,
                max: 100,
                divisions: 10,
                label: '${s.quality}%',
                activeColor: colors.primary,
                onChanged: (v) => c.change(() => s.quality = v.round()),
                onChangeEnd: (_) {
                  if (Get.isRegistered<AdsService>()) {
                    Get.find<AdsService>().showFeatureAd();
                  }
                },
              ),
            ],
            const Divider(height: 28),
            AppSwitchTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Only selected pages'),
              subtitle: Text(
                c.flow.p.isCodeGeneration
                    ? '${c.selectedCount} codes selected · ${c.flow.p.activeRows.length} total'
                    : '${c.selectedCount} selected · ${c.flow.p.activeRows.length} total',
              ),
              value: s.selected,
              onChanged: (v) {
                if (v && c.selectedCount == 0) {
                  choosePages();
                } else {
                  c.change(() => s.selected = v);
                }
              },
            ),
            TextButton.icon(
              onPressed: choosePages,
              icon: const AppIcon('image', size: 18),
              label: const Text('Choose pages'),
            ),
          ]),
          if (!c.flow.p.isCodeGeneration && c.destination.value == 'mobile')
            section(context, 'Export quality', [
              Row(
                children: [
                  for (final q in [
                    (
                      'low',
                      'Low',
                      '1080px',
                      'Fast · Small file',
                    ),
                    (
                      'medium',
                      'Medium',
                      '1920px',
                      'Standard HD · Crisp',
                    ),
                    (
                      'high',
                      'High',
                      '4K',
                      'Ultra HD · Sharpest',
                    ),
                  ])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => c.setMobileQuality(q.$1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 4,
                            ),
                            decoration: BoxDecoration(
                              color: c.mobileQuality.value == q.$1
                                  ? colors.primary.withValues(alpha: .12)
                                  : colors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: c.mobileQuality.value == q.$1
                                    ? colors.primary
                                    : colors.outlineVariant,
                                width: c.mobileQuality.value == q.$1 ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (c.mobileQuality.value == q.$1)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(right: 3),
                                          child: AppIcon(
                                            'check',
                                            size: 13,
                                            color: colors.primary,
                                          ),
                                        ),
                                      Text(
                                        q.$2,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: c.mobileQuality.value == q.$1
                                              ? colors.primary
                                              : colors.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    q.$3,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 11,
                                      color: c.mobileQuality.value == q.$1
                                          ? colors.primary
                                          : colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    q.$4,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Row(
                  children: [
                    AppIcon('fit', size: 18, color: colors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Output resolution · ${pixels.$1} × ${pixels.$2} px',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${s.longEdge} px longest edge · ${s.dpi} DPI',
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ]),
          if (c.flow.p.isCodeGeneration)
            section(
              context,
              c.destination.value == 'mobile'
                  ? 'Mobile output'
                  : 'Print output',
              [OutputOptions(controller: c)],
            )
          else if (c.destination.value == 'printing')
            section(context, 'Size & clarity', [
              DropdownButtonFormField<String>(
                icon: const AppIcon('down', size: 18),
                key: ValueKey(s.paper),
                initialValue: s.paper,
                decoration: const InputDecoration(labelText: 'Print size'),
                isExpanded: true,
                items: [
                  for (final value in [
                    'Original',
                    'A4 landscape',
                    'A4 portrait',
                    'Letter',
                  ])
                    DropdownMenuItem(value: value, child: Text(value)),
                ],
                onChanged: (v) => c.change(() => s.paper = v!, triggerAd: true),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 4,
                runSpacing: 8,
                children: [
                  for (final dpi in [150, 300, 600])
                    OptionPill(
                      label: '$dpi DPI',
                      selected: s.longEdge == 0 && s.dpi == dpi,
                      onTap:
                          () => c.change(() {
                            s.dpi = dpi;
                            s.longEdge = 0;
                          }, triggerAd: true),
                      compact: true,
                    ),
                  OptionPill(
                    label: '4K',
                    selected: s.longEdge == 3840,
                    onTap:
                        () => c.change(
                          () => s.longEdge = 3840,
                          triggerAd: true,
                        ),
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${pixels.$1} × ${pixels.$2} px',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                s.longEdge > 0
                    ? '${s.longEdge} px on the longest edge.'
                    : 'Higher DPI gives more detail for printing.',
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
              ),
            ]),
          if (!c.flow.p.isCodeGeneration && c.destination.value == 'printing')
            section(context, 'Custom size & code checks', [
              OutputOptions(controller: c),
            ]),
          section(context, 'Files', [
            TextButton(
              onPressed: () => openGenerationHistory(c.flow),
              child: const Text('Previous exports'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const AppIcon('file'),
              title: Text(OutputNames.base(c.flow.p)),
              subtitle: const Text('Uses the filenames set in Preview'),
            ),
            AppSwitchTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bundle in a ZIP'),
              value: s.zip,
              onChanged: (v) => c.change(() => s.zip = v),
            ),
            if (s.format == 'pdf')
              Text(
                'Large PDFs split into smaller volumes for smoother exports.',
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
              ),
          ]),
        ],
      );
    }),
    bottom: Obx(() {
      controller.revision.value;
      controller.flow.revision.value;
      return controller.busy.value || controller.result.value != null
          ? const SizedBox.shrink()
          : Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed:
                    controller.pageCount == 0 ||
                            controller.flow.p.isCodeGeneration &&
                                controller.flow.p.codeLayout.error != null ||
                            controller.settings.customSize &&
                                (controller.settings.customWidth <= 0 ||
                                    controller.settings.customHeight <= 0)
                        ? null
                        : () => controller.run(),
                child: Text(
                  controller.flow.p.isCodeGeneration
                      ? 'Create ${controller.outputPageCount} ${controller.settings.format.startsWith('pdf') ? 'print page${controller.outputPageCount == 1 ? '' : 's'}' : 'file${controller.outputPageCount == 1 ? '' : 's'}'}'
                      : 'Create ${controller.pageCount} pages',
                ),
              ),
            ),
          );
    }),
  );
}

class _ShareShortcut extends StatelessWidget {
  const _ShareShortcut({required this.target, required this.onTap});
  final ExportShareTarget target;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 76,
    child: Semantics(
      button: true,
      enabled: onTap != null,
      label: 'Share to ${target.label}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                Opacity(
                  opacity: onTap == null ? .4 : 1,
                  child:
                      target.icon == null
                          ? const AppIcon('share', size: 36)
                          : Image.memory(
                            target.icon!,
                            width: 36,
                            height: 36,
                            filterQuality: FilterQuality.high,
                            errorBuilder:
                                (_, __, ___) =>
                                    const AppIcon('share', size: 36),
                          ),
                ),
                const SizedBox(height: 8),
                Text(
                  target.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
