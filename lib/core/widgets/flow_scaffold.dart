import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../features/editor/project_flow_controller.dart';
import 'app_icon.dart';
import '../theme/app_theme.dart';

class StepProgressBar extends StatelessWidget {
  const StepProgressBar({super.key});
  @override
  Widget build(BuildContext context) {
    final flow = Get.find<ProjectFlowController>();
    return Obx(() {
      flow.revision.value;
      final p = flow.p;
      if (flow.exporting.value) {
        return Column(
          children: [
            LinearProgressIndicator(
              value:
                  flow.exportTotal.value == 0
                      ? 0
                      : flow.exportDone.value / flow.exportTotal.value,
              minHeight: 2,
            ),
            SizedBox(
              height: 64,
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      'Exporting ${flow.exportDone.value} of ${flow.exportTotal.value}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: flow.cancelExport,
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
          ],
        );
      }

      return Column(
        children: [
          LinearProgressIndicator(
            value: (p.step + 1) / 5,
            minHeight: 2,
            backgroundColor: AppTheme.highlight,
          ),
          SizedBox(
            height: 64,
            child: Row(
              children: List.generate(
                5,
                (i) => Expanded(
                  child: InkWell(
                    onTap: i <= p.completed ? () => flow.go(i) : null,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color:
                                i == p.step
                                    ? AppTheme.teal
                                    : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child:
                              i < p.step
                                  ? const AppIcon(
                                    'check',
                                    size: 17,
                                    color: AppTheme.teal,
                                  )
                                  : Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                      color:
                                          i == p.step
                                              ? Colors.white
                                              : AppTheme.muted,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          ['Images', 'Data', 'Design', 'Preview', 'Export'][i],
                          style: TextStyle(
                            fontSize: 11,
                            color:
                                i == p.step
                                    ? Theme.of(context).colorScheme.primary
                                    : AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
}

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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        icon: const AppIcon('back', color: Colors.white),
        onPressed: () async {
          await Get.find<ProjectFlowController>().flush();
          Get.offAllNamed('/');
        },
      ),
      title: Text(title),
      actions: actions,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(66),
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          child: const StepProgressBar(),
        ),
      ),
    ),
    body: body,
    bottomNavigationBar: bottom == null ? null : SafeArea(child: bottom!),
  );
}
