import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../domain/entities/project.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/bento_widgets.dart';
import '../../data/services/code_service.dart';
import '../editor/project_flow_controller.dart';
import '../editor/code_style_sheet.dart';
import '../export/code_layout_controls.dart';
import '../preview/generation_history.dart';

class CodeSetup extends StatefulWidget {
  const CodeSetup({super.key, required this.flow});
  final ProjectFlowController flow;
  @override
  State<CodeSetup> createState() => _CodeSetupState();
}

class _CodeSetupState extends State<CodeSetup> {
  bool spacingHistory = false;
  LayerModel? get primary =>
      widget.flow.p.layers.where((l) => l.isCode).firstOrNull;
  void save(LayerModel layer, {bool history = true}) => widget.flow.change(
    () => widget.flow.p.changeLayer(layer, null),
    history: history,
  );
  void addCode() => widget.flow.change(
    () => widget.flow.p.layers.add(
      LayerModel(
        id: newId(),
        type: widget.flow.p.generationMode == 'qr' ? 'qr' : 'barcode',
        text:
            widget.flow.p.headers.isEmpty
                ? ''
                : '{${widget.flow.p.headers.first}}',
        x: 0,
        y: 0,
        w: 1,
        h: 1,
        color: 0xff000000,
        code: CodeOptions(
          enabled: true,
          kind: widget.flow.p.generationMode == 'qr' ? 'qr' : 'code128',
          margin: widget.flow.p.generationMode == 'qr' ? 4 : 10,
          label: widget.flow.p.generationMode != 'qr',
          rejectDuplicates: true,
        ),
      ),
    ),
  );
  String sample(LayerModel layer) => switch (layer.code.kind) {
    'ean13' => '5901234123457',
    'upca' => '036000291452',
    'code39' => 'ITEM-001',
    _ => 'Example 001',
  };
  String value(LayerModel layer) =>
      widget.flow.p.activeRows.isEmpty
          ? sample(layer)
          : CodeService.resolve(
            layer,
            widget.flow.p,
            widget.flow.p.activeRows.first,
            0,
          );
  Future<void> type() async {
    if (primary?.locked == true) return;
    final project = widget.flow.p;
    final choice = await showAppSheet<String>(
      'Code type',
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in CodeOptions.types.entries)
            ListTile(
              leading: AppIcon(e.key == 'qr' ? 'qr' : 'barcode'),
              title: Text(e.value),
              trailing:
                  primary?.code.kind == e.key ? const AppIcon('check') : null,
              onTap: () => Get.back(result: e.key),
            ),
        ],
      ),
    );
    if (choice == null ||
        !mounted ||
        !identical(widget.flow.project.value, project) ||
        primary == null) {
      return;
    }
    final layer = primary!.copy();
    // Changing format retains colors, label text and the previous QR logo.
    layer.type = choice == 'qr' ? 'qr' : 'barcode';
    layer.code.kind = choice;
    layer.code.enabled = true;
    layer.code.margin =
        choice == 'qr'
            ? 4
            : choice == 'data-matrix'
            ? 1
            : 10;
    layer.preserveAspect = layer.code.matrix;
    save(layer);
  }

  Future<void> appearance() async {
    final project = widget.flow.p, original = primary;
    if (original == null || original.locked) return;
    var draft = original.copy();
    final accepted = await showAppSheet<bool>(
      'Appearance',
      StatefulBuilder(
        builder:
            (context, set) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CodeStyleFields(
                  layer: draft,
                  value: value(draft),
                  showPrimaryControls: false,
                  onChanged: (l) => set(() => draft = l),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Get.back(result: true),
                    child: const Text('Apply'),
                  ),
                ),
              ],
            ),
      ),
    );
    if (accepted == true &&
        mounted &&
        identical(widget.flow.project.value, project) &&
        primary?.id == original.id) {
      save(draft);
    }
  }

  Future<void> more() async {
    final flow = widget.flow;
    final action = await showAppSheet<String>(
      'More options',
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const AppIcon('shape'),
            title: const Text('Open canvas editor'),
            subtitle: const Text(
              'Optional text, images, shapes and positioning',
            ),
            onTap: () => Get.back(result: 'editor'),
          ),
          ListTile(
            leading: const AppIcon('history'),
            title: const Text('Previous exports'),
            onTap: () => Get.back(result: 'history'),
          ),
          ListTile(
            leading: const AppIcon('undo'),
            title: const Text('Undo last change'),
            onTap: () => Get.back(result: 'undo'),
          ),
          ListTile(
            leading: const AppIcon('redo'),
            title: const Text('Redo'),
            onTap: () => Get.back(result: 'redo'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'editor') flow.go(2);
    if (action == 'history') await openGenerationHistory(flow);
    if (action == 'undo') flow.undo();
    if (action == 'redo') flow.redo();
  }

  Widget option(
    String icon,
    String title,
    String subtitle,
    VoidCallback? onTap,
  ) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: AppIcon(icon),
    title: Text(title),
    subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
    trailing: const AppIcon('next', size: 18),
    onTap: onTap,
    enabled: onTap != null,
  );
  @override
  Widget build(BuildContext context) => Obx(() {
    widget.flow.revision.value;
    final layer = primary,
        layout = widget.flow.p.codeLayout,
        colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Make it yours',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            IconButton(
              tooltip: 'Undo',
              onPressed: widget.flow.canUndo ? widget.flow.undo : null,
              icon: const AppIcon('undo'),
            ),
            IconButton(
              tooltip: 'Redo',
              onPressed: widget.flow.canRedo ? widget.flow.redo : null,
              icon: const AppIcon('redo'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (layer == null)
          FilledButton.icon(
            onPressed: addCode,
            icon: const AppIcon('add'),
            label: const Text('Add code element'),
          )
        else ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: SizedBox(
              height: layer.code.matrix ? 220 : 130,
              child: Center(
                child: AspectRatio(
                  aspectRatio:
                      (layout.widthMm / layout.heightMm).isFinite &&
                              layout.heightMm > 0
                          ? (layout.widthMm / layout.heightMm).clamp(.25, 4)
                          : 1,
                  child: CodeStylePreview(layer: layer, value: value(layer)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Space around code',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text('${layer.code.margin.round()}'),
            ],
          ),
          Slider(
            key: const ValueKey('code-surrounding-space'),
            value: layer.code.margin.clamp(0, 20),
            min: 0,
            max: 20,
            divisions: 20,
            label: '${layer.code.margin.round()}',
            onChangeStart: (_) {
              if (!spacingHistory) {
                widget.flow.snapshot();
                spacingHistory = true;
              }
            },
            onChanged:
                layer.locked
                    ? null
                    : (v) {
                      final next = primary!.copy()..code.margin = v;
                      save(next, history: false);
                    },
            onChangeEnd: (_) => spacingHistory = false,
          ),
          if (layer.locked)
            TextButton.icon(
              onPressed: () {
                final next = layer.copy()..locked = false;
                save(next);
              },
              icon: const AppIcon('unlock'),
              label: const Text('Unlock code to edit'),
            ),
          option(
            layer.code.kind == 'qr' ? 'qr' : 'barcode',
            'Code type',
            CodeOptions.types[layer.code.kind] ?? 'Choose a type',
            layer.locked ? null : type,
          ),
          const Divider(height: 1),
          BentoCard(
            highlighted: true,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: option(
              'crop',
              'Code size',
              codeSizeLabel(layout),
              () => openCodeLayout(widget.flow, sheets: false),
            ),
          ),
          const Divider(height: 1),
          option(
            'color',
            'Appearance',
            'Colors, label${layer.code.kind == 'qr' ? ', logo' : ''} and scan options',
            layer.locked ? null : appearance,
          ),
        ],
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const AppIcon('settings'),
          title: const Text('More tools'),
          trailing: const AppIcon('next', size: 18),
          onTap: more,
        ),
        if (layout.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(layout.error!, style: TextStyle(color: colors.error)),
          ),
      ],
    );
  });
}
