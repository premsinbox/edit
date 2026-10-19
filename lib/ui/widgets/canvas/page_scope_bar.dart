import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../bloc/project/project_controller.dart';

class PageScopeBar extends GetView<ProjectController> {
  const PageScopeBar({
    super.key,
    this.cropping = false,
    this.showNavigation = true,
  });

  final bool cropping;
  final bool showNavigation;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final all = controller.scope.value == EditScope.allPages;
      final index = controller.selectedPage.value;
      final total = controller.activeRows.length;
      return Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Wrap(
            spacing: 16,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.layers_outlined, size: 24),
                  const SizedBox(width: 8),
                  Text(
                    cropping
                        ? (all ? 'Crop all pages' : 'Crop this page')
                        : (all ? 'Edit all pages' : 'Edit this page'),
                  ),
                ],
              ),
              SegmentedButton<EditScope>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: EditScope.allPages,
                    label: Text('All pages'),
                  ),
                  ButtonSegment(
                    value: EditScope.thisPageOnly,
                    label: Text('This page'),
                  ),
                ],
                selected: {controller.scope.value},
                onSelectionChanged:
                    (value) => controller.scope.value = value.first,
              ),
              if (showNavigation)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Previous data row',
                      onPressed:
                          index > 0
                              ? () => controller.selectPage(index - 1)
                              : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text('${index + 1} / $total'),
                    IconButton(
                      tooltip: 'Next data row',
                      onPressed:
                          index + 1 < total
                              ? () => controller.selectPage(index + 1)
                              : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
            ],
          ),
        ),
      );
    });
  }
}
