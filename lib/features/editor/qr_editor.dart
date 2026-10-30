import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/utils/variables.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/option_pill.dart';
import 'editor_controller.dart';
import '../../domain/entities/project.dart';
import '../../data/services/code_service.dart';
import '../../data/services/code_painter.dart';

Future<String?> openQrEditor(
  EditorController c, {
  String? initial,
  CodeOptions? options,
}) => showAppSheet<String>(
  options?.kind != 'qr' && options != null
      ? 'Barcode content'
      : 'QR code content',
  _QrEditor(controller: c, initial: initial, options: options),
);

class _QrEditor extends StatefulWidget {
  const _QrEditor({required this.controller, this.initial, this.options});
  final CodeOptions? options;
  final EditorController controller;
  final String? initial;
  @override
  State<_QrEditor> createState() => _QrEditorState();
}

class _QrEditorState extends State<_QrEditor> {
  late final input = TextEditingController(text: widget.initial ?? '');
  String mode = 'column';
  String? column;
  @override
  void initState() {
    super.initState();
    final headers = widget.controller.flow.p.headers;
    final match = RegExp(r'^\{([^{}]+)\}$').firstMatch(widget.initial ?? '');
    column = headers.contains(match?[1]) ? match![1] : null;
    if (headers.isEmpty || widget.initial != null && column == null) {
      mode = 'custom';
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final flow = widget.controller.flow, p = flow.p;
    final options = widget.options ?? CodeOptions();
    final template =
        mode == 'column'
            ? (column == null ? '' : '{$column}')
            : input.text.trim();
    final value = Variables.resolve(
      template,
      flow.recipient?.cells ?? {},
      flow.page.value,
      p.name,
    );
    final missing = Variables.missing(template, p.headers);
    final error =
        template.isEmpty
            ? 'Choose a column or enter your own content.'
            : missing.isNotEmpty
            ? 'Missing column: ${missing.join(', ')}'
            : value.trim().isEmpty
            ? 'This column is empty on the current page.'
            : CodeService.error(value, options);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          children: [
            if (p.headers.isNotEmpty)
              OptionPill(
                label: 'Spreadsheet column',
                selected: mode == 'column',
                onTap: () => setState(() => mode = 'column'),
              ),
            OptionPill(
              label: 'Custom content',
              selected: mode == 'custom',
              onTap: () => setState(() => mode = 'custom'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (mode == 'column')
          DropdownButtonFormField<String>(
            key: const ValueKey('qr-column'),
            initialValue: column,
            isExpanded: true,
            icon: const AppIcon('down'),
            decoration: const InputDecoration(
              labelText: 'Column to encode',
              hintText: 'Choose a column',
            ),
            items: [
              for (final h in p.headers)
                DropdownMenuItem(value: h, child: Text(h)),
            ],
            onChanged: (v) => setState(() => column = v),
          )
        else
          TextField(
            key: const ValueKey('qr-custom'),
            controller: input,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Text, link or template',
              hintText: 'https://example.com',
            ),
            onChanged: (_) => setState(() {}),
          ),
        const SizedBox(height: 12),
        if (error == null) ...[
          Center(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(8),
              child: SizedBox(
                width: 180,
                height: options.matrix ? 150 : 80,
                child: CustomPaint(
                  painter: CodePainter(
                    LayerModel(
                      id: 'draft',
                      type: options.kind == 'qr' ? 'qr' : 'barcode',
                      color: 0xff000000,
                      code: options,
                    ),
                    value,
                  ),
                ),
              ),
            ),
          ),
          Text(
            value,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ] else
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: error == null ? () => Get.back(result: template) : null,
          child: Text(
            options.kind == 'qr'
                ? (widget.initial == null ? 'Add QR code' : 'Update QR code')
                : (widget.initial == null ? 'Add barcode' : 'Update barcode'),
          ),
        ),
      ],
    );
  }
}
