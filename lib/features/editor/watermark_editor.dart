import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/option_pill.dart';
import '../../domain/entities/project.dart';
import '../../data/services/certificate_renderer.dart';
import 'editor_controller.dart';

Future<void> openWatermarkEditor(EditorController c) async {
  c.endTextEdit();
  final valid = c.captureContext();
  final current = c.selectedLayer.value;
  final existing = current?.type == 'watermark' ? current : null;
  if (existing?.locked == true) return;
  c.watermarkDraft.value =
      existing?.copy() ??
      LayerModel(
        id: newId(),
        type: 'watermark',
        text: 'CONFIDENTIAL',
        x: -.3,
        y: -.3,
        w: 1.6,
        h: 1.6,
        size: 48,
        color: 0xff667781,
        opacity: .35,
        angle: -math.pi / 6,
        pattern: 'medium',
      );
  final saved = await showAppSheet<bool>(
    'Watermark',
    _WatermarkControls(controller: c),
    scrollable: false,
  );
  final draft = c.watermarkDraft.value;
  c.watermarkDraft.value = null;
  if (saved == true && draft != null && valid()) {
    c.flow.saveLayer(draft);
    c.select(draft);
  }
}

class _WatermarkControls extends StatefulWidget {
  const _WatermarkControls({required this.controller});
  final EditorController controller;
  @override
  State<_WatermarkControls> createState() => _WatermarkControlsState();
}

class _WatermarkControlsState extends State<_WatermarkControls> {
  late final text = TextEditingController(
    text: widget.controller.watermarkDraft.value!.text,
  );
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void update(void Function(LayerModel) fn) {
    final l = widget.controller.watermarkDraft.value!.copy();
    fn(l);
    widget.controller.watermarkDraft.value = l;
  }

  Widget slider(
    String label,
    double value,
    double min,
    double max,
    void Function(double) changed,
    String suffix,
  ) => Column(
    children: [
      Row(
        children: [
          Text(label),
          const Spacer(),
          Text(
            '${value.round()}$suffix',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
      Slider(
        key: ValueKey('watermark-${label.toLowerCase()}'),
        value: value.clamp(min, max),
        min: min,
        max: max,
        onChanged: changed,
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => Obx(() {
    final c = widget.controller, l = c.watermarkDraft.value;
    if (l == null) return const SizedBox.shrink();
    final preview = Project.fromJson(c.flow.p.toJson());
    final layers = [...c.flow.visibleLayers.where((e) => e.id != l.id), l];
    return LayoutBuilder(
      builder: (context, limits) {
        final height = math.min(640.0, limits.maxHeight);
        return SizedBox(
          height: height,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: math.min(140.0, height * .28),
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AspectRatio(
                      aspectRatio: c.flow.p.ratio,
                      child: CustomPaint(
                        key: const ValueKey('watermark-live-preview'),
                        painter: CertificatePainter(
                          project: preview,
                          row: c.flow.recipient,
                          index: c.flow.page.value,
                          images: Map.of(c.images),
                          layers: layers,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        key: const ValueKey('watermark-text'),
                        controller: text,
                        decoration: InputDecoration(
                          labelText: 'Watermark text',
                          suffixIcon: IconButton(
                            onPressed: () {
                              text.clear();
                              update((l) => l.text = '');
                            },
                            icon: const AppIcon('close'),
                          ),
                        ),
                        textInputAction: TextInputAction.done,
                        onChanged: (v) => update((l) => l.text = v),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 44,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final value in [
                              'CONFIDENTIAL',
                              'PROPERTY OF',
                              'SAMPLE',
                            ])
                              OptionPill(
                                label: value,
                                selected: l.text == value,
                                onTap: () {
                                  text.text = value;
                                  update((l) => l.text = value);
                                },
                                compact: true,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      slider(
                        'Opacity',
                        l.opacity * 100,
                        0,
                        100,
                        (v) => update((l) => l.opacity = v / 100),
                        '%',
                      ),
                      slider(
                        'Size',
                        l.size,
                        12,
                        180,
                        (v) => update((l) => l.size = v),
                        '',
                      ),
                      slider(
                        'Rotation',
                        l.angle * 180 / math.pi,
                        -180,
                        180,
                        (v) => update((l) => l.angle = v * math.pi / 180),
                        '°',
                      ),
                      const Text('Pattern'),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 4,
                        runSpacing: 8,
                        children: [
                          for (final e
                              in {
                                'single': 'Single',
                                'sparse': 'Sparse grid',
                                'medium': 'Medium grid',
                                'dense': 'Dense grid',
                              }.entries)
                            OptionPill(
                              label: e.value,
                              selected: l.pattern == e.key,
                              onTap: () => update((l) => l.pattern = e.key),
                              compact: true,
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        children: [
                          for (final color in [
                            0xff667781,
                            0xff111b21,
                            0xffffffff,
                            0xff008069,
                            0xffe53935,
                            0xff1976d2,
                          ])
                            Semantics(
                              label:
                                  'Watermark color ${color.toRadixString(16)}',
                              button: true,
                              selected: l.color == color,
                              child: InkWell(
                                onTap: () => update((l) => l.color = color),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: Color(color),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color:
                                          l.color == color
                                              ? Theme.of(
                                                context,
                                              ).colorScheme.primary
                                              : Theme.of(
                                                context,
                                              ).colorScheme.outlineVariant,
                                      width: l.color == color ? 3 : 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  OutlinedButton(
                    onPressed: () => Get.back(result: false),
                    child: const Text('Discard'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed:
                          l.text.trim().isEmpty
                              ? null
                              : () => Get.back(result: true),
                      child: const Text('Save watermark'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  });
}
