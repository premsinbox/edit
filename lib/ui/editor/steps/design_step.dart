import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../bloc/project/project_controller.dart';
import '../../widgets/canvas/canva_bottom_toolbar.dart';
import '../../widgets/canvas/certificate_canvas.dart';

class DesignStep extends GetView<ProjectController> {
  const DesignStep({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (!controller.canDesign) {
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.design_services_outlined, size: 88),
                const SizedBox(height: 16),
                Text(
                  controller.hasBackgrounds
                      ? 'Add data to create your pages'
                      : 'Start with your master image',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Each spreadsheet row becomes one image. Add text, images or variables to one page or all pages.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed:
                      () => controller.setStep(
                        controller.hasBackgrounds
                            ? ProjectStep.data
                            : ProjectStep.images,
                      ),
                  icon: const Icon(Icons.add_circle_outline, size: 36),
                  label: Text(
                    controller.hasBackgrounds ? 'Add data' : 'Add master image',
                  ),
                ),
              ],
            ),
          ),
        );
      }
      return LayoutBuilder(
        builder:
            (context, constraints) => Column(
              children: [
                const Expanded(child: CertificateCanvas()),
                CanvaBottomToolbar(availableHeight: constraints.maxHeight),
              ],
            ),
      );
    });
  }
}
