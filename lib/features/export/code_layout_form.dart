import '../../core/widgets/bento_widgets.dart';
import 'package:flutter/material.dart';
import '../../core/widgets/app_icon.dart';
import '../../domain/entities/project.dart';
import '../../core/widgets/option_pill.dart';

class CodeLayoutForm extends StatefulWidget {
  const CodeLayoutForm({
    super.key,
    required this.layout,
    required this.onChanged,
    this.sheets = true,
  });
  final CodeLayout layout;
  final ValueChanged<CodeLayout> onChanged;
  final bool sheets;
  @override
  State<CodeLayoutForm> createState() => _CodeLayoutFormState();
}

class _CodeLayoutFormState extends State<CodeLayoutForm> {
  late CodeLayout draft = CodeLayout.fromJson(widget.layout.toJson());
  void edit(void Function(CodeLayout) fn) {
    setState(() => fn(draft));
    widget.onChanged(CodeLayout.fromJson(draft.toJson()));
  }

  Widget field(
    String label,
    double value,
    void Function(double) set, {
    bool integer = false,
  }) => TextFormField(
    key: ValueKey('$label-${draft.unit}'),
    initialValue: value.toString().replaceFirst(RegExp(r'\.0$'), ''),
    keyboardType: TextInputType.numberWithOptions(decimal: !integer),
    decoration: InputDecoration(labelText: label),
    onChanged:
        (v) => edit(
          (_) => (set(
            integer
                ? (int.tryParse(v)?.toDouble() ?? 0)
                : ((double.tryParse(v)?.isFinite ?? false)
                    ? double.parse(v)
                    : 0),
          )),
        ),
  );
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final unit in ['mm', 'cm', 'inch', 'px'])
            OptionPill(
              label: unit,
              selected: draft.unit == unit,
              onTap:
                  () => edit((l) {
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
            child: field('Output width', draft.width, (v) => draft.width = v),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: field(
              'Output height',
              draft.height,
              (v) => draft.height = v,
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final dpi in [150, 300, 600])
            OptionPill(
              label: '$dpi DPI',
              selected: draft.dpi == dpi,
              onTap: () => edit((l) => l.dpi = dpi),
            ),
        ],
      ),
      if (widget.sheets) ...[
        const SizedBox(height: 24),
        DropdownButtonFormField<String>(
          icon: const AppIcon('down', size: 18),
          initialValue: draft.layout,
          decoration: const InputDecoration(labelText: 'PDF / print layout'),
          items: const [
            DropdownMenuItem(
              value: 'single',
              child: Text('One label per page'),
            ),
            DropdownMenuItem(value: 'sheet', child: Text('Label sheets')),
            DropdownMenuItem(
              value: 'roll',
              child: Text('Roll / thermal labels'),
            ),
          ],
          onChanged: (v) => edit((l) => l.layout = v!),
        ),
        if (draft.layout == 'sheet') ...[
          AppSwitchTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Fit codes to page'),
            subtitle: const Text('Keep proportions while filling each cell'),
            value: draft.fitToPage,
            onChanged: (v) => edit((l) => l.fitToPage = v),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: field(
                  'Sheet width · mm',
                  draft.sheetWidth,
                  (v) => draft.sheetWidth = v,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: field(
                  'Sheet height · mm',
                  draft.sheetHeight,
                  (v) => draft.sheetHeight = v,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: field(
                  'Columns',
                  draft.columns.toDouble(),
                  (v) => draft.columns = v.toInt(),
                  integer: true,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: field(
                  'Rows',
                  draft.rows.toDouble(),
                  (v) => draft.rows = v.toInt(),
                  integer: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: field(
                  'Horizontal gap · mm',
                  draft.gapX,
                  (v) => draft.gapX = v,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: field(
                  'Vertical gap · mm',
                  draft.gapY,
                  (v) => draft.gapY = v,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          field('Sheet margin · mm', draft.margin, (v) => draft.margin = v),
        ],
      ],
      if (draft.error != null)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text(
            draft.error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
    ],
  );
}
