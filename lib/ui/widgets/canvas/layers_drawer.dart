import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../bloc/project/project_controller.dart';

class LayersDrawer extends GetView<ProjectController> {
  const LayersDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final elements = controller.elementsForSelectedPage().reversed.toList();
      return Card(
        margin: EdgeInsets.zero,
        child: ListView.separated(
          padding: const EdgeInsets.all(8),
          itemCount: elements.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final element = elements[index];
            return ListTile(
              selected: element.id == controller.selectedElementId.value,
              leading: Icon(
                element.hidden ? Icons.visibility_off : Icons.layers,
              ),
              title: Text(
                element.template,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(element.type.name),
              onTap: () => controller.selectElement(element.id),
              trailing: Wrap(
                spacing: 0,
                children: [
                  IconButton(
                    tooltip: element.locked ? 'Unlock' : 'Lock',
                    onPressed: () {
                      controller.selectElement(element.id);
                      controller.updateSelected(
                        (item) => item.copyWith(locked: !item.locked),
                      );
                    },
                    icon: Icon(element.locked ? Icons.lock : Icons.lock_open),
                  ),
                  IconButton(
                    tooltip: element.hidden ? 'Show' : 'Hide',
                    onPressed: () {
                      controller.selectElement(element.id);
                      controller.updateSelected(
                        (item) => item.copyWith(hidden: !item.hidden),
                      );
                    },
                    icon: Icon(
                      element.hidden ? Icons.visibility_off : Icons.visibility,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    });
  }
}
