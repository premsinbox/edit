import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'editor_controller.dart';
import 'editor_toolbar.dart';
import 'canvas_workspace.dart';
import '../../core/widgets/flow_scaffold.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/option_pill.dart';

class EditorView extends GetView<EditorController> {
  const EditorView({super.key});
  @override
  Widget build(BuildContext context) {
    final scaffold = FlowScaffold(
      title: 'Design certificate',
      body: Obx(() {
        final typing = controller.editingText.value;
        return LayoutBuilder(
          builder:
              (context, constraints) => SingleChildScrollView(
                child: SizedBox(
                  height: math.max(typing ? 150 : 300, constraints.maxHeight),
                  child: Column(
                    children: [
                      Offstage(
                        offstage: typing,
                        child: _EditorControls(controller: controller),
                      ),
                      Expanded(child: CanvasWorkspace(controller: controller)),
                      if (!typing)
                        Obx(() {
                          controller.flow.revision.value;
                          final flow = controller.flow;
                          final cropping = controller.cropDraft.value != null;
                          return SizedBox(
                            height: 42,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  tooltip: 'Previous page',
                                  onPressed:
                                      !cropping && flow.page.value > 0
                                          ? () {
                                            flow.page.value--;
                                            controller.refreshSelected();
                                          }
                                          : null,
                                  icon: const AppIcon('back', size: 18),
                                ),
                                Text(
                                  flow.p.activeRows.isEmpty
                                      ? 'Master design'
                                      : 'Certificate ${flow.page.value + 1} of ${flow.p.activeRows.length}',
                                ),
                                if (flow.recipient != null)
                                  Flexible(
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: Text(
                                        flow
                                                .recipient!
                                                .cells
                                                .values
                                                .firstOrNull ??
                                            '',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color:
                                              Theme.of(
                                                context,
                                              ).colorScheme.onSurfaceVariant,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                IconButton(
                                  tooltip: 'Next page',
                                  onPressed:
                                      !cropping &&
                                              flow.page.value <
                                                  flow.p.activeRows.length - 1
                                          ? () {
                                            flow.page.value++;
                                            controller.refreshSelected();
                                          }
                                          : null,
                                  icon: const AppIcon('next', size: 18),
                                ),
                              ],
                            ),
                          );
                        }),
                      if (!typing)
                        SizedBox(
                          height: 44,
                          child: Obx(
                            () => ListView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              children: [
                                Center(
                                  child: Text(
                                    'Insert field  ',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color:
                                          Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                for (final header in controller.flow.p.headers)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ActionChip(
                                      backgroundColor:
                                          Theme.of(
                                            context,
                                          ).colorScheme.surfaceContainerLow,
                                      label: Text(
                                        '{$header}',
                                        style: TextStyle(
                                          color:
                                              Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                        ),
                                      ),
                                      onPressed:
                                          controller.cropDraft.value != null
                                              ? null
                                              : () => controller.addText(
                                                '{$header}',
                                              ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        );
      }),
      bottom: Obx(() {
        controller.editingText.value;
        controller.textPanel.value;
        final layer = controller.selectedLayer.value;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          transitionBuilder:
              (child, animation) => SlideTransition(
                position: Tween(
                  begin: const Offset(0, .4),
                  end: Offset.zero,
                ).animate(animation),
                child: FadeTransition(opacity: animation, child: child),
              ),
          child:
              controller.cropDraft.value != null
                  ? CropToolBar(
                    key: const ValueKey('crop-toolbar'),
                    controller: controller,
                  )
                  : layer == null
                  ? DefaultToolBar(
                    key: const ValueKey('default'),
                    controller: controller,
                  )
                  : EditToolBar(
                    key: ValueKey('${layer.type}-${layer.id}'),
                    controller: controller,
                    layer: layer,
                  ),
        );
      }),
    );
    // Reuse the scaffold when selection changes. Canvas and tool observers are
    // intentionally local so a pointer update doesn't rebuild the whole screen.
    return Obx(
      () => PopScope(
        canPop:
            controller.selectedLayer.value == null &&
            controller.cropDraft.value == null &&
            !controller.editingText.value,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) {
            if (controller.editingText.value) {
              controller.endTextEdit();
            } else if (controller.cropDraft.value != null) {
              controller.cancelCrop();
            } else {
              controller.select(null);
            }
          }
        },
        child: scaffold,
      ),
    );
  }
}

class _EditorControls extends StatelessWidget {
  const _EditorControls({required this.controller});
  final EditorController controller;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 46,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Obx(() {
        final c = controller, cropping = c.cropDraft.value != null;
        return Row(
          children: [
            IconButton(
              tooltip: 'Undo',
              onPressed:
                  cropping
                      ? null
                      : () {
                        c.flow.undo();
                        c.refreshSelected();
                      },
              icon: const AppIcon('undo'),
            ),
            IconButton(
              tooltip: 'Redo',
              onPressed:
                  cropping
                      ? null
                      : () {
                        c.flow.redo();
                        c.refreshSelected();
                      },
              icon: const AppIcon('redo'),
            ),
            PopupMenuButton<double>(
              enabled: !cropping,
              onSelected: c.setZoom,
              itemBuilder:
                  (_) => [
                    for (final z in [.5, 1.0, 2.0])
                      PopupMenuItem(
                        value: z,
                        child: Text('${(z * 100).round()}%'),
                      ),
                    const PopupMenuItem(value: 1, child: Text('Fit')),
                  ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text('${(c.zoom.value * 100).round()}%'),
              ),
            ),
            IconButton(
              tooltip: 'Fit to screen',
              onPressed: cropping ? null : () => c.setZoom(1),
              icon: const AppIcon('fit'),
            ),
            const SizedBox(width: 6),
            for (final pageOnly in [false, true])
              OptionPill(
                label: pageOnly ? 'This page' : 'All pages',
                selected: c.flow.pageOnly.value == pageOnly,
                compact: true,
                onTap:
                    cropping || pageOnly && c.flow.recipient == null
                        ? null
                        : () {
                          c.flow.pageOnly.value = pageOnly;
                          c.refreshSelected();
                        },
              ),
          ],
        );
      }),
    ),
  );
}
