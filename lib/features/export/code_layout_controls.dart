import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/option_pill.dart';
import '../../core/widgets/bento_widgets.dart';
import '../../domain/entities/project.dart';
import '../../data/services/code_sheet_renderer.dart';
import '../editor/project_flow_controller.dart';
import 'code_layout_form.dart';

String compactNumber(double value) =>
    value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
String codeSizeLabel(CodeLayout l) =>
    '${compactNumber(l.width)} × ${compactNumber(l.height)} ${l.unit}';
String printLayoutLabel(CodeLayout l) =>
    l.layout == 'sheet'
        ? '${l.columns} × ${l.rows} · ${compactNumber(l.pageWidth)} × ${compactNumber(l.pageHeight)} mm'
        : l.layout == 'roll'
        ? 'Thermal / roll · ${codeSizeLabel(l)}'
        : 'Single · ${codeSizeLabel(l)}';

Future<void> openCodeLayout(
  ProjectFlowController flow, {
  bool sheets = true,
  Set<String>? previewRowIds,
}) async {
  final original = flow.p;
  final result = await showAppSheet<CodeLayout>(
    sheets ? 'Print layout' : 'Code size',
    _LayoutEditor(
      original: original,
      selected: previewRowIds ?? flow.selectedPages.toSet(),
      sheets: sheets,
    ),
    scrollable: false,
  );
  if (result == null ||
      !identical(flow.project.value, original) ||
      flow.navigationLocked) {
    return;
  }
  flow.change(() {
    original.codeLayout = result;
    original.ratio = result.widthMm / result.heightMm;
  });
}

class _LayoutEditor extends StatefulWidget {
  const _LayoutEditor({
    required this.original,
    required this.selected,
    required this.sheets,
  });
  final Project original;
  final Set<String> selected;
  final bool sheets;
  @override
  State<_LayoutEditor> createState() => _LayoutEditorState();
}

class _LayoutEditorState extends State<_LayoutEditor> {
  late final preview = Project.fromJson(widget.original.toJson());
  late CodeLayout draft = CodeLayout.fromJson(
    widget.original.codeLayout.toJson(),
  );
  int epoch = 0;
  bool get sample => widget.original.activeRows.isEmpty;
  @override
  void initState() {
    super.initState();
    if (sample) {
      preview.rows = [Recipient(id: 'layout-sample', cells: {})];
      for (final layer in preview.layers.where((l) => l.isCode)) {
        layer.text = switch (layer.code.kind) {
          'ean13' => '5901234123457',
          'upca' => '036000291452',
          _ => 'EXAMPLE-001',
        };
      }
    }
  }

  Widget live(BuildContext context) {
    if (draft.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            draft.error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      );
    }
    preview.codeLayout = CodeLayout.fromJson(draft.toJson());
    preview.ratio = draft.widthMm / draft.heightMm;
    final rows =
        preview.activeRows
            .where(
              (r) =>
                  sample ||
                  widget.selected.isEmpty ||
                  widget.selected.contains(r.id),
            )
            .take(draft.capacity)
            .toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Expanded(
          child: Center(
            child: CodeSheetThumbnail(
              key: const ValueKey('live-layout-preview'),
              project: preview,
              rows: rows,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          sample ? 'Sample preview' : 'Live preview',
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget fields() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (!widget.sheets)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final size in [
                (25.0, 25.0, '25 mm'),
                (40.0, 40.0, '40 mm'),
                (50.0, 30.0, '50 × 30'),
                (58.0, 40.0, 'Thermal'),
                (100.0, 150.0, 'Shipping'),
                (63.5, 38.1, 'A4 labels'),
              ])
                OutlinedButton(
                  onPressed:
                      () => setState(() {
                        draft.width = size.$1;
                        draft.height = size.$2;
                        draft.unit = 'mm';
                        if (size.$3 == 'Thermal' || size.$3 == 'Shipping') {
                          draft.layout = 'roll';
                        }
                        if (size.$3 == 'A4 labels') {
                          draft.layout = 'sheet';
                          draft.fitToPage = false;
                          draft.columns = 3;
                          draft.rows = 7;
                          draft.gapX = 2.5;
                          draft.gapY = 0;
                          draft.margin = 7;
                          draft.sheetWidth = 210;
                          draft.sheetHeight = 297;
                        }
                        epoch++;
                      }),
                  child: Text(size.$3),
                ),
            ],
          ),
        ),
      CodeLayoutForm(
        key: ValueKey(epoch),
        layout: draft,
        sheets: widget.sheets,
        onChanged: (value) => setState(() => draft = value),
      ),
    ],
  );
  Widget apply() => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: draft.error == null ? () => Get.back(result: draft) : null,
      child: const Text('Apply'),
    ),
  );
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limits) {
      final height = math.min(700.0, limits.maxHeight);
      if (limits.maxWidth > 520 && height < 300) {
        return SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: live(context),
                ),
              ),
              Expanded(
                flex: 3,
                child: SingleChildScrollView(
                  child: Column(
                    children: [fields(), const SizedBox(height: 12), apply()],
                  ),
                ),
              ),
            ],
          ),
        );
      }
      if (height < 190) {
        return SizedBox(
          height: height,
          child: SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(height: 64, child: live(context)),
                fields(),
                apply(),
              ],
            ),
          ),
        );
      }
      return SizedBox(
        height: height,
        child: Column(
          children: [
            BentoCard(
              padding: const EdgeInsets.all(10),
              child: SizedBox(
                height: (height * .31).clamp(76, 200),
                child: live(context),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(child: SingleChildScrollView(child: fields())),
            const SizedBox(height: 12),
            apply(),
          ],
        ),
      );
    },
  );
}

class CodeLayoutChoices extends StatelessWidget {
  const CodeLayoutChoices({super.key, required this.flow});
  final ProjectFlowController flow;
  @override
  Widget build(BuildContext context) => Obx(() {
    flow.revision.value;
    final l = flow.p.codeLayout;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final e
            in {'single': 'Single', '3x3': '3 × 3', '3x4': '3 × 4'}.entries)
          OptionPill(
            label: e.value,
            selected: l.preset == e.key,
            onTap: () => flow.change(() => l.usePreset(e.key)),
          ),
        OutlinedButton.icon(
          onPressed: () => openCodeLayout(flow),
          icon: const AppIcon('settings', size: 18),
          label: const Text('Custom'),
        ),
      ],
    );
  });
}
