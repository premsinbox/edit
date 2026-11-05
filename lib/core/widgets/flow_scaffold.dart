import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../features/editor/project_flow_controller.dart';
import '../../routes/app_routes.dart';
import '../../features/ads/ad_placements.dart';
import 'app_icon.dart';
import '../utils/feedback.dart';

class StepProgressBar extends StatelessWidget {
  const StepProgressBar({super.key});
  @override
  Widget build(BuildContext context) {
    final flow = Get.find<ProjectFlowController>();
    return Obx(() {
      flow.revision.value;
      final p = flow.p;
      final colors = Theme.of(context).colorScheme;
      if (flow.exporting.value) {
        return Column(
          children: [
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      flow.exportStage.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed:
                        flow.exportStage.value == 'Cancelling…'
                            ? null
                            : flow.cancelExport,
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
            LinearProgressIndicator(
              value:
                  flow.exportTotal.value == 0 ||
                          flow.exportDone.value == flow.exportTotal.value
                      ? null
                      : flow.exportDone.value / flow.exportTotal.value,
              minHeight: 2,
            ),
          ],
        );
      }
      final steps = p.isCodeGeneration ? [0, 1, 3, 4] : [0, 1, 2, 3, 4];
      final labels = [
        p.isCodeGeneration ? 'Setup' : 'Images',
        'Data',
        'Design',
        'Preview',
        'Export',
      ];
      return Column(
        children: [
          SizedBox(
            height: 44,
            child: Row(
              children: List.generate(steps.length, (position) {
                final i = steps[position];
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 5,
                    ),
                    child: Material(
                      color:
                          i == p.step
                              ? colors.primary.withValues(alpha: .07)
                              : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: i <= p.completed ? () => flow.go(i) : null,
                        child: Center(
                          child: Text(
                            labels[i],
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight:
                                  i == p.step
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                              color:
                                  i == p.step
                                      ? colors.primary
                                      : i <= p.completed
                                      ? colors.onSurfaceVariant
                                      : colors.outline,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          LinearProgressIndicator(
            value:
                (steps
                        .indexWhere((s) => s >= p.step)
                        .clamp(0, steps.length - 1) +
                    1) /
                steps.length,
            minHeight: 2,
            backgroundColor: colors.surfaceContainerHighest,
          ),
        ],
      );
    });
  }
}

/// Workspace pages use a compact in-content progress header, without an AppBar.
class FlowScaffold extends StatelessWidget {
  const FlowScaffold({
    super.key,
    required this.title,
    required this.body,
    this.bottom,
    this.actions,
  });
  final String title;
  final Widget body;
  final Widget? bottom;
  final List<Widget>? actions;
  @override
  Widget build(BuildContext context) => Obx(
    () => PopScope(
      canPop: !Get.find<ProjectFlowController>().navigationLocked,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && Get.find<ProjectFlowController>().navigationLocked) {
          notice('Finish or cancel the current export action before leaving.');
        }
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Semantics(
                label: title,
                header: true,
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Projects',
                      onPressed:
                          Get.find<ProjectFlowController>().navigationLocked
                              ? null
                              : () async {
                                final flow = Get.find<ProjectFlowController>();
                                await flow.flush();
                                if (flow.hasUnsavedChanges) return;
                                Get.offAllNamed(AppRoutes.dashboard);
                              },
                      icon: const AppIcon('back', size: 20),
                    ),
                    const Expanded(child: StepProgressBar()),
                    ...?actions,
                  ],
                ),
              ),
              Expanded(child: body),
              if (bottom != null) SafeArea(top: false, child: bottom!),
              const AdBannerDock(),
            ],
          ),
        ),
      ),
    ),
  );
}
