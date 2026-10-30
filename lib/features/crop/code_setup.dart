import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../domain/entities/project.dart';
import '../../core/widgets/option_pill.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/app_icon.dart';
import '../../data/services/code_service.dart';
import '../editor/project_flow_controller.dart';
import '../editor/code_style_sheet.dart';

class CodeSetup extends StatefulWidget {
  const CodeSetup({super.key, required this.flow});
  final ProjectFlowController flow;
  @override
  State<CodeSetup> createState() => _CodeSetupState();
}

class _CodeSetupState extends State<CodeSetup> {
  bool recorded = false;
  int presetEpoch = 0;
  void change(void Function(Project) fn) {
    if (!recorded) {
      widget.flow.snapshot();
      recorded = true;
    }
    widget.flow.change(() {
      fn(widget.flow.p);
      final l = widget.flow.p.codeLayout;
      if (l.widthMm > 0 && l.heightMm > 0) {
        widget.flow.p.ratio = l.widthMm / l.heightMm;
      }
    }, history: false);
  }

  Widget number(
    String label,
    double value,
    void Function(double) set, {
    String? suffix,
  }) => TextFormField(
    key: ValueKey('$label-${widget.flow.p.codeLayout.unit}-$presetEpoch'),
    initialValue: value.toString().replaceFirst(RegExp(r'\.0$'), ''),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: label, suffixText: suffix),
    onChanged: (v) => change((_) => (set(double.tryParse(v) ?? 0))),
  );
  LayerModel ensureCode(Project p) {
    final existing = p.layers.where((l) => l.isCode).firstOrNull;
    if (existing != null) return existing;
    final code = LayerModel(
      id: newId(),
      type: p.generationMode == 'qr' ? 'qr' : 'barcode',
      text: p.headers.isEmpty ? '' : '{${p.headers.first}}',
      x: 0,
      y: 0,
      w: 1,
      h: 1,
      color: 0xff000000,
      code: CodeOptions(
        enabled: true,
        kind: p.generationMode == 'qr' ? 'qr' : 'code128',
        rejectDuplicates: true,
      ),
    );
    p.layers.add(code);
    return code;
  }

  Future<void> templates() async {
    await showAppSheet(
      'Code templates',
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in CodeOptions.types.entries)
            ListTile(
              leading: AppIcon(e.key == 'qr' ? 'qr' : 'barcode'),
              title: Text(e.value),
              subtitle: Text(
                e.key == 'qr'
                    ? 'Verification links · square'
                    : e.key == 'ean13' || e.key == 'upca'
                    ? 'Retail product label'
                    : 'Inventory / tracking label',
              ),
              onTap: () {
                change((p) {
                  final code = ensureCode(p);
                  code.type = e.key == 'qr' ? 'qr' : 'barcode';
                  code.code = CodeOptions(
                    enabled: true,
                    kind: e.key,
                    label: e.key != 'qr',
                    margin:
                        e.key == 'qr'
                            ? 4
                            : e.key == 'data-matrix'
                            ? 1
                            : 10,
                    rejectDuplicates: true,
                  );
                  code.color = 0xff000000;
                  code.preserveAspect = code.code.matrix;
                  p.codeLayout.width = code.code.matrix ? 40 : 60;
                  p.codeLayout.height = code.code.matrix ? 40 : 30;
                  p.codeLayout.unit = 'mm';
                });
                setState(() => presetEpoch++);
                Get.back();
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    widget.flow.revision.value;
    final p = widget.flow.p,
        l = p.codeLayout,
        layer = p.layers.where((e) => e.isCode).firstOrNull;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          p.generationMode == 'qr' ? 'Bulk QR codes' : 'Bulk barcodes',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        const Text(
          'Use the same Data → Design → Preview → Export workflow. Codes and extra text remain editable on the canvas.',
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: templates,
          icon: const AppIcon('barcode', size: 18),
          label: const Text('Code templates'),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          icon: const AppIcon('down', size: 18),
          decoration: const InputDecoration(labelText: 'Size preset'),
          items: const [
            DropdownMenuItem(value: 'custom', child: Text('Custom')),
            DropdownMenuItem(value: '25', child: Text('Square · 25 × 25 mm')),
            DropdownMenuItem(value: '50', child: Text('Label · 50 × 30 mm')),
            DropdownMenuItem(
              value: '58',
              child: Text('Thermal roll · 58 × 40 mm'),
            ),
            DropdownMenuItem(
              value: '100',
              child: Text('Shipping · 100 × 150 mm'),
            ),
            DropdownMenuItem(
              value: 'a4',
              child: Text('A4 labels · 63.5 × 38.1 mm'),
            ),
          ],
          initialValue: 'custom',
          onChanged: (value) {
            if (value == 'custom') return;
            change((p) {
              final layout = p.codeLayout;
              layout.unit = 'mm';
              switch (value) {
                case '25':
                  layout.width = 25;
                  layout.height = 25;
                  layout.layout = 'single';
                case '50':
                  layout.width = 50;
                  layout.height = 30;
                  layout.layout = 'single';
                case '58':
                  layout.width = 58;
                  layout.height = 40;
                  layout.layout = 'roll';
                case '100':
                  layout.width = 100;
                  layout.height = 150;
                  layout.layout = 'roll';
                case 'a4':
                  layout.width = 63.5;
                  layout.height = 38.1;
                  layout.layout = 'sheet';
                  layout.columns = 3;
                  layout.rows = 7;
                  layout.gapX = 2.5;
                  layout.gapY = 0;
                  layout.margin = 7;
                  layout.sheetWidth = 210;
                  layout.sheetHeight = 297;
              }
            });
            setState(() => presetEpoch++);
          },
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final unit in ['mm', 'cm', 'inch', 'px'])
              OptionPill(
                label: unit,
                selected: l.unit == unit,
                onTap:
                    () => change((p) {
                      final w = l.widthMm, h = l.heightMm;
                      l.unit = unit;
                      l.width = CodeLayout.fromMm(w, unit, l.dpi);
                      l.height = CodeLayout.fromMm(h, unit, l.dpi);
                    }),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: number(
                'Width',
                l.width,
                (v) => l.width = v,
                suffix: l.unit,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: number(
                'Height',
                l.height,
                (v) => l.height = v,
                suffix: l.unit,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            for (final dpi in [150, 300, 600])
              OptionPill(
                label: '$dpi DPI',
                selected: l.dpi == dpi,
                onTap: () => change((_) => l.dpi = dpi),
              ),
          ],
        ),
        const SizedBox(height: 24),
        if (layer == null) ...[
          const Text('Add a code element to continue designing your labels.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => change(ensureCode),
            icon: const AppIcon('add'),
            label: const Text('Add code element'),
          ),
        ] else
          CodeStyleFields(
            key: ValueKey('style-${layer.id}-$presetEpoch'),
            layer: layer,
            value:
                p.activeRows.isEmpty
                    ? ''
                    : CodeService.resolve(layer, p, p.activeRows.first, 0),
            onChanged: (next) => change((p) => p.changeLayer(next, null)),
          ),
        if (l.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              l.error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  });
}
