import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/option_pill.dart';
import '../../domain/entities/project.dart';
import '../editor/project_flow_controller.dart';
import 'code_layout_form.dart';

String compactNumber(double value) =>
    value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
String codeSizeLabel(CodeLayout layout) =>
    '${compactNumber(layout.width)} × ${compactNumber(layout.height)} ${layout.unit}';
String printLayoutLabel(CodeLayout layout) =>
    layout.layout == 'sheet'
        ? '${layout.columns} × ${layout.rows} · ${compactNumber(layout.pageWidth)} × ${compactNumber(layout.pageHeight)} mm'
        : layout.layout == 'roll'
        ? 'Thermal / roll · ${codeSizeLabel(layout)}'
        : 'Single · ${codeSizeLabel(layout)}';

Future<void> openCodeLayout(
  ProjectFlowController flow, {
  bool sheets = true,
}) async {
  final original = flow.p;
  var draft = CodeLayout.fromJson(original.codeLayout.toJson());
  var epoch = 0;
  final result = await showAppSheet<CodeLayout>(
    sheets ? 'Print layout' : 'Code size',
    StatefulBuilder(
      builder:
          (context, set) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!sheets)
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
                              () => set(() {
                                draft.width = size.$1;
                                draft.height = size.$2;
                                draft.unit = 'mm';
                                if (size.$3 == 'Thermal' ||
                                    size.$3 == 'Shipping') {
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
                sheets: sheets,
                onChanged: (value) => set(() => draft = value),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed:
                      draft.error == null
                          ? () => Get.back(result: draft)
                          : null,
                  child: const Text('Apply'),
                ),
              ),
            ],
          ),
    ),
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

class CodeLayoutChoices extends StatelessWidget {
  const CodeLayoutChoices({super.key, required this.flow});
  final ProjectFlowController flow;
  @override
  Widget build(BuildContext context) => Obx(() {
    flow.revision.value;
    final layout = flow.p.codeLayout;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry
            in {'single': 'Single', '3x3': '3 × 3', '3x4': '3 × 4'}.entries)
          OptionPill(
            label: entry.value,
            selected: layout.preset == entry.key,
            onTap: () => flow.change(() => layout.usePreset(entry.key)),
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
