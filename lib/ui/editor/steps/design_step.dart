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
      if (controller.activeRows.isEmpty && controller.value.rows.isNotEmpty) {
        return const Center(
          child: Text('All rows are skipped. Unskip a row in the Data step.'),
        );
      }
      return Column(
        children: const [
          _ScopeBanner(),
          Expanded(child: CertificateCanvas()),
          CanvaBottomToolbar(),
        ],
      );
    });
  }
}

class _ScopeBanner extends GetView<ProjectController> {
  const _ScopeBanner();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final all = controller.scope.value == EditScope.allPages;
      final pageIndex = controller.selectedPage.value;
      final totalPages = controller.activeRows.length;
      final pageLabel = totalPages > 0 ? '${pageIndex + 1} of $totalPages' : '1';

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        color: all ? const Color(0xFF1E293B) : const Color(0xFFD97706),
        child: Row(
          children: [
            Icon(
              all ? Icons.public : Icons.looks_one,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                all
                    ? 'Editing Master Template (applies to all $totalPages certificates)'
                    : 'Editing Certificate $pageLabel (single page override)',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SegmentedButton<EditScope>(
              showSelectedIcon: false,
              style: ButtonStyle(
                foregroundColor: const WidgetStatePropertyAll(Colors.white),
                side: const WidgetStatePropertyAll(
                  BorderSide(color: Colors.white38),
                ),
                visualDensity: VisualDensity.compact,
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 8),
                ),
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  return states.contains(WidgetState.selected)
                      ? Colors.white24
                      : Colors.transparent;
                }),
              ),
              segments: const [
                ButtonSegment(
                  value: EditScope.allPages,
                  label: Text('All Pages', style: TextStyle(fontSize: 11)),
                ),
                ButtonSegment(
                  value: EditScope.thisPageOnly,
                  label: Text('Single Page', style: TextStyle(fontSize: 11)),
                ),
              ],
              selected: {controller.scope.value},
              onSelectionChanged: (val) => controller.scope.value = val.first,
            ),
          ],
        ),
      );
    });
  }
}
