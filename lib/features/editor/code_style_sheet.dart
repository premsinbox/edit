import '../../core/widgets/bento_widgets.dart';
import 'dart:io';
import 'dart:ui' as ui;
import '../../core/utils/feedback.dart';
import 'package:flutter/material.dart';
import '../../core/widgets/app_icon.dart';
import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';
import '../../core/widgets/app_sheet.dart';
import '../../domain/entities/project.dart';
import '../../data/repositories/project_repository.dart';
import '../../data/services/code_painter.dart';
import '../../data/services/code_service.dart';
import 'editor_controller.dart';

Future<void> openCodeStyle(EditorController c) async {
  final current = c.captureContext(), original = c.selectedLayer.value;
  if (original == null || original.locked || !original.isCode) return;
  var draft = original.copy()..code.enabled = true;
  final ok = await showAppSheet<bool>(
    'Code options',
    StatefulBuilder(
      builder:
          (context, set) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CodeStyleFields(
                layer: draft,
                value: CodeService.resolve(
                  draft,
                  c.flow.p,
                  c.flow.recipient,
                  c.flow.page.value,
                ),
                onChanged: (layer) => set(() => draft = layer),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Get.back(result: true),
                child: const Text('Apply code options'),
              ),
            ],
          ),
    ),
  );
  if (ok == true && current() && c.selectedLayer.value?.id == original.id) {
    draft.type = draft.code.kind == 'qr' ? 'qr' : 'barcode';
    draft.preserveAspect = draft.code.matrix;
    c.flow.saveLayer(draft);
    c.select(draft);
  }
}

class CodeStyleFields extends StatefulWidget {
  const CodeStyleFields({
    super.key,
    required this.layer,
    required this.value,
    required this.onChanged,
    this.showPrimaryControls = true,
  });
  final bool showPrimaryControls;
  final LayerModel layer;
  final String value;
  final ValueChanged<LayerModel> onChanged;
  @override
  State<CodeStyleFields> createState() => _CodeStyleFieldsState();
}

class _CodeStyleFieldsState extends State<CodeStyleFields> {
  bool picking = false;
  void change(void Function(LayerModel) edit) {
    final layer = widget.layer.copy();
    edit(layer);
    layer.code.enabled = true;
    widget.onChanged(layer);
  }

  String sample(String type) => switch (type) {
    'ean13' => '5901234123457',
    'upca' => '036000291452',
    'code39' => 'ITEM-001',
    _ => 'Example 001',
  };
  Future<void> logo() async {
    if (picking) return;
    setState(() => picking = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['png', 'jpg', 'jpeg'],
      );
      if (!mounted || picked?.files.single.path == null) return;
      final codec = await ui.instantiateImageCodec(
        await File(picked!.files.single.path!).readAsBytes(),
        targetWidth: 128,
      );
      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
      if (!mounted) return;
      final path = await Get.find<ProjectRepository>().importAsset(
        picked.files.single.path!,
      );
      if (mounted) {
        change((l) {
          l.code.logoPath = path;
          l.code.correction = 'H';
        });
      } else {
        await File(path).delete();
      }
    } catch (e) {
      if (mounted) {
        notice('Could not add the logo. Choose a readable PNG or JPG image.');
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final layer = widget.layer, o = layer.code;
    final value = widget.value.isEmpty ? sample(o.kind) : widget.value;
    final problem = CodeService.error(value, o);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: o.matrix ? 180 : 112,
          child: CodeStylePreview(layer: layer, value: value),
        ),
        if (widget.value.isEmpty)
          const Text(
            'Sample preview · add your values in Data',
            textAlign: TextAlign.center,
          ),
        if (problem != null)
          Text(
            problem,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 16),
        if (widget.showPrimaryControls)
          DropdownButtonFormField<String>(
            icon: const AppIcon('down', size: 18),
            key: ValueKey('code-type-${o.kind}'),
            initialValue: o.kind,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Code type'),
            items: [
              for (final e in CodeOptions.types.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged:
                (v) => change((l) {
                  l.code.kind = v!;
                  l.type = v == 'qr' ? 'qr' : 'barcode';
                  l.code.margin = l.code.matrix ? 4 : 10;
                  l.preserveAspect = l.code.matrix;
                }),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                key: ValueKey('fg-${layer.id}'),
                initialValue: (layer.color & 0xffffff)
                    .toRadixString(16)
                    .padLeft(6, '0'),
                decoration: const InputDecoration(
                  labelText: 'Foreground hex',
                  prefixText: '#',
                ),
                onChanged: (v) {
                  final color = int.tryParse(v.replaceAll('#', ''), radix: 16);
                  if (color != null && v.replaceAll('#', '').length == 6) {
                    change((l) => l.color = 0xff000000 | color);
                  }
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextFormField(
                key: ValueKey('bg-${layer.id}'),
                initialValue: (o.background & 0xffffff)
                    .toRadixString(16)
                    .padLeft(6, '0'),
                decoration: const InputDecoration(
                  labelText: 'Background hex',
                  prefixText: '#',
                ),
                onChanged: (v) {
                  final color = int.tryParse(v.replaceAll('#', ''), radix: 16);
                  if (color != null && v.replaceAll('#', '').length == 6) {
                    change((l) => l.code.background = 0xff000000 | color);
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (widget.showPrimaryControls) ...[
          Text('Quiet-zone margin · ${o.margin.round()} modules'),
          Slider(
            value: o.margin.clamp(0, 20),
            min: 0,
            max: 20,
            divisions: 20,
            onChanged: (v) => change((l) => l.code.margin = v),
          ),
          const Text(
            'Keep at least 4 modules for QR, 1 for Data Matrix, and 10 for linear codes.',
            style: TextStyle(fontSize: 12),
          ),
        ],
        if (o.kind == 'qr') ...[
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            icon: const AppIcon('down', size: 18),
            key: ValueKey('ec-${o.correction}-${o.logoPath}'),
            initialValue: o.logoPath.isNotEmpty ? 'H' : o.correction,
            decoration: const InputDecoration(labelText: 'QR error correction'),
            items: [
              for (final e
                  in {
                    'L': 'L · 7%',
                    'M': 'M · 15%',
                    'Q': 'Q · 25%',
                    'H': 'H · 30%',
                  }.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged:
                o.logoPath.isNotEmpty
                    ? null
                    : (v) => change((l) => l.code.correction = v!),
          ),
          Row(
            children: [
              TextButton.icon(
                onPressed: picking ? null : logo,
                icon: const AppIcon('image'),
                label: Text(picking ? 'Loading…' : 'Center logo'),
              ),
              if (o.logoPath.isNotEmpty)
                TextButton(
                  onPressed: () => change((l) => l.code.logoPath = ''),
                  child: const Text('Remove'),
                ),
            ],
          ),
          if (o.logoPath.isNotEmpty)
            Row(
              children: [
                Image.file(
                  File(o.logoPath),
                  width: 40,
                  height: 40,
                  errorBuilder: (_, __, ___) => const AppIcon('warning'),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '16% center logo · H correction is required. Run Scan check after changes.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
        ],
        AppSwitchTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Label under code'),
          value: o.label,
          onChanged: (v) => change((l) => l.code.label = v),
        ),
        if (o.label)
          TextFormField(
            key: ValueKey('label-${layer.id}'),
            initialValue: o.labelText,
            decoration: const InputDecoration(
              labelText: 'Label text (optional)',
              hintText: 'Uses the encoded value when empty',
            ),
            onChanged: (v) => change((l) => l.code.labelText = v),
          ),
        AppSwitchTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Reject duplicate values'),
          subtitle: const Text(
            'Disable when intentionally reusing the same value.',
          ),
          value: o.rejectDuplicates,
          onChanged: (v) => change((l) => l.code.rejectDuplicates = v),
        ),
      ],
    );
  }
}

class CodeStylePreview extends StatelessWidget {
  const CodeStylePreview({super.key, required this.layer, required this.value});
  final LayerModel layer;
  final String value;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = box.biggest.shortestSide * .16;
      double labelHeight = 0;
      if (layer.code.label && layer.code.logoPath.isNotEmpty) {
        try {
          labelHeight =
              CodeService.drawing(
                value,
                layer.code,
                box.maxWidth,
                box.maxHeight,
              ).fontSize *
              1.6;
        } catch (_) {
          /* Invalid data is drawn by CodePainter. */
        }
      }
      return Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: CodePainter(layer, value)),
          ),
          if (layer.code.kind == 'qr' && layer.code.logoPath.isNotEmpty)
            Positioned(
              left: (box.maxWidth - side) / 2 - 2,
              top: (box.maxHeight - labelHeight - side) / 2 - 2,
              child: Container(
                color: Color(layer.code.background),
                padding: const EdgeInsets.all(2),
                child: Image.file(
                  File(layer.code.logoPath),
                  width: side,
                  height: side,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const AppIcon('warning'),
                ),
              ),
            ),
        ],
      );
    },
  );
}
