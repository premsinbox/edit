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

    void handleStepSelection(int index) =>
        controller.setStep(ProjectStep.values[index]);

    return PopScope(
      canPop: true,
      onPopInvokedWithResult:
          (_, __) => controller.flushAutosave(snapshotLabel: 'Closed project'),
      child: Obx(() {
        final selectedStep = controller.step.value;

        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back),
              onPressed: () async {
                await controller.flushAutosave(snapshotLabel: 'Closed project');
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
          bottomNavigationBar:
              MediaQuery.sizeOf(context).width >= 980
                  ? null
                  : NavigationBar(
                    height: 88,
                    selectedIndex: selectedStep.index,
                    onDestinationSelected: handleStepSelection,
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.image_outlined, size: 36),
                        label: 'Master',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.table_chart_outlined, size: 36),
                        label: 'Data',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.design_services_outlined, size: 36),
                        label: 'Design',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.download_outlined, size: 36),
                        label: 'Export',
                      ),
                    ],
                  ),
          body: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 980;
                final content = _StepContent(step: selectedStep);

                if (wide) {
                  return Row(
                    children: [
                      NavigationRail(
                        selectedIndex: selectedStep.index,
                        labelType: NavigationRailLabelType.all,
                        onDestinationSelected: handleStepSelection,
                        destinations: const [
                          NavigationRailDestination(
                            icon: Icon(Icons.image_outlined, size: 36),
                            label: Text('Master'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.table_chart_outlined, size: 36),
                            label: Text('Data'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(
                              Icons.design_services_outlined,
                              size: 36,
                            ),
                            label: Text('Design'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.download_outlined, size: 36),
                            label: Text('Export'),
                          ),
                        ],
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: content),
                    ],
                  );
                }

                return content;
              },
            ),
          ),
        );
      }),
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
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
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
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.edit_outlined,
              size: 16,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: .5),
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
