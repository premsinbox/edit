import 'package:flutter/material.dart';
import '../../domain/entities/code_options.dart';
import '../../core/widgets/option_pill.dart';
import 'export_controller.dart';
import 'code_layout_form.dart';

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
          Text(
            'Label size & print layout',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          CodeLayoutForm(
            layout: p.codeLayout,
            onChanged: (layout) {
              c.flow.change(() {
                p.codeLayout = layout;
                if (layout.widthMm > 0 && layout.heightMm > 0) {
                  p.ratio = layout.widthMm / layout.heightMm;
                }
              });
              c.change(() => s.dpi = layout.dpi);
            },
          ),
          const SizedBox(height: 8),
          const Text(
            'PNG and SVG contain one code/design each. Combined PDF uses the selected sheet or roll layout.',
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
