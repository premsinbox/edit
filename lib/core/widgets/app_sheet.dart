import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'app_icon.dart';

Future<T?> showAppSheet<T>(
  String title,
  Widget child, {
  bool scrollable = true,
}) => Get.bottomSheet<T>(
  AppSheet(title: title, scrollable: scrollable, child: child),
  isScrollControlled: true,
  persistent: false,
  backgroundColor: Colors.transparent,
);

class AppSheet extends StatelessWidget {
  const AppSheet({
    super.key,
    required this.title,
    required this.child,
    this.scrollable = true,
  });
  final String title;
  final Widget child;
  final bool scrollable;
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: math.max(
            100,
            media.size.height -
                media.viewInsets.bottom -
                media.padding.top -
                24,
          ),
        ),
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 32,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close sheet',
                      onPressed: () => Get.back(),
                      icon: const AppIcon('close', size: 20),
                    ),
                  ],
                ),
              ),
              Flexible(
                child:
                    scrollable
                        ? SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          child: child,
                        )
                        : Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          child: child,
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<String?> chooseOption(String title, Map<String, String> options) =>
    showAppSheet<String>(
      title,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in options.entries)
            ListTile(
              title: Text(e.value),
              onTap: () => Get.back(result: e.key),
            ),
        ],
      ),
    );
