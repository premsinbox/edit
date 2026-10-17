import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../bloc/crop/crop_controller.dart';
import '../../bloc/data_import/data_import_controller.dart';
import '../../bloc/export/export_controller.dart';
import '../../bloc/project/project_controller.dart';
import 'steps/backgrounds_step.dart';
import 'steps/data_step.dart';
import 'steps/design_step.dart';
import 'steps/export_step.dart';

class ProjectEditorScreen extends StatelessWidget {
  const ProjectEditorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<ProjectController>();
    if (!Get.isRegistered<CropController>()) {
      Get.put(CropController(controller));
    }
    if (!Get.isRegistered<DataImportController>()) {
      Get.put(DataImportController(controller));
    }
    if (!Get.isRegistered<ExportController>()) {
      Get.put(ExportController(controller));
    }

    void handleStepSelection(int index) {
      final target = ProjectStep.values[index];
      if (target == ProjectStep.images || target == ProjectStep.data) {
        controller.setStep(target);
        return;
      }

      if (!controller.canDesign) {
        if (!controller.hasBackgrounds && !controller.hasData) {
          Get.snackbar(
            'Setup Incomplete',
            'Please add at least one background image and import data before designing.',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.black87,
            colorText: Colors.white,
            duration: const Duration(seconds: 3),
          );
        } else if (!controller.hasBackgrounds) {
          Get.snackbar(
            'Background Required',
            'Please add a background image in the Images tab first.',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.black87,
            colorText: Colors.white,
            duration: const Duration(seconds: 3),
          );
        } else {
          Get.snackbar(
            'Data Required',
            'Please import an Excel or CSV file in the Data tab first.',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.black87,
            colorText: Colors.white,
            duration: const Duration(seconds: 3),
          );
        }
        return;
      }

      controller.setStep(target);
    }

    return PopScope(
      canPop: true,
      onPopInvokedWithResult:
          (_, __) => controller.flushAutosave(snapshotLabel: 'Closed project'),
      child: Obx(
        () {
          final canDesign = controller.canDesign;

          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back),
                onPressed: () async {
                  await controller.flushAutosave(
                    snapshotLabel: 'Closed project',
                  );
                  Get.back();
                },
              ),
              title: _EditableProjectTitle(controller: controller),
              actions: [
                if (controller.autosaving.value)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Center(
                      child: SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: 'Undo',
                  onPressed: controller.undo,
                  icon: const Icon(Icons.undo),
                ),
                IconButton(
                  tooltip: 'Redo',
                  onPressed: controller.redo,
                  icon: const Icon(Icons.redo),
                ),
              ],
            ),
            body: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 980;
                final content = _StepContent(step: controller.step.value);

                if (wide) {
                  return Row(
                    children: [
                      NavigationRail(
                        selectedIndex: controller.step.value.index,
                        labelType: NavigationRailLabelType.all,
                        onDestinationSelected: handleStepSelection,
                        destinations: [
                          const NavigationRailDestination(
                            icon: Icon(Icons.image_outlined),
                            selectedIcon: Icon(Icons.image),
                            label: Text('Images'),
                          ),
                          const NavigationRailDestination(
                            icon: Icon(Icons.table_chart_outlined),
                            selectedIcon: Icon(Icons.table_chart),
                            label: Text('Data'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(
                              canDesign
                                  ? Icons.design_services_outlined
                                  : Icons.lock_outline,
                              color: canDesign ? null : Colors.grey,
                            ),
                            selectedIcon: Icon(
                              canDesign
                                  ? Icons.design_services
                                  : Icons.lock,
                              color: canDesign ? null : Colors.grey,
                            ),
                            label: Text(
                              canDesign ? 'Design' : 'Design (Locked)',
                              style: TextStyle(
                                color: canDesign ? null : Colors.grey,
                              ),
                            ),
                          ),
                          NavigationRailDestination(
                            icon: Icon(
                              canDesign
                                  ? Icons.download_outlined
                                  : Icons.lock_outline,
                              color: canDesign ? null : Colors.grey,
                            ),
                            selectedIcon: Icon(
                              canDesign ? Icons.download : Icons.lock,
                              color: canDesign ? null : Colors.grey,
                            ),
                            label: Text(
                              canDesign ? 'Export' : 'Export (Locked)',
                              style: TextStyle(
                                color: canDesign ? null : Colors.grey,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: content),
                    ],
                  );
                }

                return Column(
                  children: [
                    Expanded(child: content),
                    NavigationBar(
                      selectedIndex: controller.step.value.index,
                      onDestinationSelected: handleStepSelection,
                      destinations: [
                        const NavigationDestination(
                          icon: Icon(Icons.image_outlined),
                          selectedIcon: Icon(Icons.image),
                          label: 'Images',
                        ),
                        const NavigationDestination(
                          icon: Icon(Icons.table_chart_outlined),
                          selectedIcon: Icon(Icons.table_chart),
                          label: 'Data',
                        ),
                        NavigationDestination(
                          icon: Icon(
                            canDesign
                                ? Icons.design_services_outlined
                                : Icons.lock_outline,
                            color: canDesign ? null : Colors.grey,
                          ),
                          selectedIcon: Icon(
                            canDesign
                                ? Icons.design_services
                                : Icons.lock,
                            color: canDesign ? null : Colors.grey,
                          ),
                          label: canDesign ? 'Design' : 'Design (Locked)',
                        ),
                        NavigationDestination(
                          icon: Icon(
                            canDesign
                                ? Icons.download_outlined
                                : Icons.lock_outline,
                            color: canDesign ? null : Colors.grey,
                          ),
                          selectedIcon: Icon(
                            canDesign ? Icons.download : Icons.lock,
                            color: canDesign ? null : Colors.grey,
                          ),
                          label: canDesign ? 'Export' : 'Export (Locked)',
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _EditableProjectTitle extends StatefulWidget {
  const _EditableProjectTitle({required this.controller});

  final ProjectController controller;

  @override
  State<_EditableProjectTitle> createState() => _EditableProjectTitleState();
}

class _EditableProjectTitleState extends State<_EditableProjectTitle> {
  bool _isEditing = false;
  late TextEditingController _textCtrl;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _textCtrl = TextEditingController(text: widget.controller.value.name);
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus && _isEditing) {
        _submit();
      }
    });
  }

  @override
  void didUpdateWidget(covariant _EditableProjectTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEditing) {
      _textCtrl.text = widget.controller.value.name;
    }
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _isEditing = false);
    if (_textCtrl.text.trim().isNotEmpty) {
      widget.controller.updateProjectName(_textCtrl.text.trim());
    } else {
      _textCtrl.text = widget.controller.value.name;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isEditing) {
      return SizedBox(
        height: 38,
        width: 260,
        child: TextField(
          controller: _textCtrl,
          focusNode: _focusNode,
          autofocus: true,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
          decoration: InputDecoration(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            suffixIcon: IconButton(
              icon: const Icon(Icons.check, size: 18),
              onPressed: _submit,
            ),
          ),
          onSubmitted: (_) => _submit(),
        ),
      );
    }

    return InkWell(
      onTap: () {
        setState(() {
          _isEditing = true;
          _textCtrl.text = widget.controller.value.name;
        });
        _focusNode.requestFocus();
      },
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                widget.controller.value.name,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.edit_outlined,
              size: 16,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: .5),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepContent extends StatelessWidget {
  const _StepContent({required this.step});

  final ProjectStep step;

  @override
  Widget build(BuildContext context) {
    return switch (step) {
      ProjectStep.images => const BackgroundsStep(),
      ProjectStep.data => const DataStep(),
      ProjectStep.design => const DesignStep(),
      ProjectStep.export => const ExportStep(),
    };
  }
}
