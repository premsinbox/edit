import 'package:flutter/material.dart';
import '../../domain/entities/code_options.dart';
import '../../core/widgets/option_pill.dart';
import 'export_controller.dart';
import 'code_layout_controls.dart';

class OutputOptions extends StatelessWidget {
  const OutputOptions({super.key, required this.controller});
  final ExportController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller, s = c.settings, p = c.flow.p;
    if (p.isCodeGeneration) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CodeLayoutChoices(flow: c.flow),
          const SizedBox(height: 12),
          Text(printLayoutLabel(p.codeLayout)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final dpi in [150, 300, 600])
                OptionPill(
                  label: '$dpi DPI',
                  selected: p.codeLayout.dpi == dpi,
                  onTap: () => c.flow.change(() => p.codeLayout.dpi = dpi),
                ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'PDF uses this print layout. PNG and SVG save one code per file.',
            style: TextStyle(fontSize: 12),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Scan-check every code'),
            subtitle: const Text(
              'Digital decoding at export size. Large batches take longer.',
            ),
            value: p.codeLayout.scanEach,
            onChanged: (v) => c.flow.change(() => p.codeLayout.scanEach = v),
          ),
        ],
      );
    }
    return Column(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Custom output size'),
          value: s.customSize,
          onChanged:
              (v) => c.change(() {
                s.customSize = v;
                if (v && s.customWidth <= 0) {
                  s.customWidth = 210;
                  s.customHeight = 297;
                }
              }),
        ),
        if (s.customSize) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final unit in ['mm', 'cm', 'inch', 'px'])
                OptionPill(
                  label: unit,
                  selected: s.unit == unit,
                  onTap:
                      () => c.change(() {
                        final widthMm = CodeLayout.mm(
                              s.customWidth,
                              s.unit,
                              s.dpi,
                            ),
                            heightMm = CodeLayout.mm(
                              s.customHeight,
                              s.unit,
                              s.dpi,
                            );
                        s.unit = unit;
                        s.customWidth = CodeLayout.fromMm(widthMm, unit, s.dpi);
                        s.customHeight = CodeLayout.fromMm(
                          heightMm,
                          unit,
                          s.dpi,
                        );
                      }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  key: ValueKey('custom-width-${s.unit}'),
                  initialValue: s.customWidth.toString(),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: 'Width · ${s.unit}'),
                  onChanged:
                      (v) => c.change(
                        () => s.customWidth = double.tryParse(v) ?? 0,
                      ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: TextFormField(
                  key: ValueKey('custom-height-${s.unit}'),
                  initialValue: s.customHeight.toString(),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: 'Height · ${s.unit}'),
                  onChanged:
                      (v) => c.change(
                        () => s.customHeight = double.tryParse(v) ?? 0,
                      ),
                ),
              ),
            ],
          ),
          if (s.customWidth <= 0 || s.customHeight <= 0)
            Text(
              'Enter a positive width and height.',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
        if (p.layers.any((l) => l.isCode))
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Scan-check codes before export'),
            value: s.scanEach,
            onChanged: (v) => c.change(() => s.scanEach = v),
          ),
      ],
    );
  }
}
