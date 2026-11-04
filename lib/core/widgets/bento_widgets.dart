import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'app_icon.dart';

class BentoCard extends StatelessWidget {
  const BentoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.highlighted = false,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool highlighted;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: padding,
      decoration: BoxDecoration(
        color: highlighted ? c.primaryContainer : c.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color:
              highlighted
                  ? c.primary.withValues(alpha: .35)
                  : c.outlineVariant.withValues(alpha: .65),
        ),
      ),
      child: child,
    );
  }
}

class BentoSegmented<T> extends StatelessWidget {
  const BentoSegmented({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.icons = const {},
  });
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  final Map<T, String> icons;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          for (final e in options.entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: value == e.key,
                child: Material(
                  color: value == e.key ? c.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onChanged(e.key),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (icons[e.key] != null) ...[
                              AppIcon(
                                icons[e.key]!,
                                size: 18,
                                color:
                                    value == e.key
                                        ? c.primary
                                        : c.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                            ],
                            Flexible(
                              child: Text(
                                e.value,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight:
                                      value == e.key
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                  color:
                                      value == e.key
                                          ? c.primary
                                          : c.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class AppSwitchTile extends StatelessWidget {
  const AppSwitchTile({
    super.key,
    required this.value,
    required this.onChanged,
    required this.title,
    this.subtitle,
    this.dense = false,
    this.contentPadding = const EdgeInsets.symmetric(
      horizontal: 16,
      vertical: 4,
    ),
  });
  final bool value;
  final bool dense;
  final ValueChanged<bool>? onChanged;
  final Widget title;
  final Widget? subtitle;
  final EdgeInsetsGeometry contentPadding;
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: ListTile(
      contentPadding: contentPadding,
      title: title,
      subtitle: subtitle,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      trailing: SizedBox(
        width: 62,
        height: 48,
        child: Center(
          child: CupertinoSwitch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    ),
  );
}

class BentoQuickAction extends StatelessWidget {
  const BentoQuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });
  final String icon, label;
  final VoidCallback? onTap;
  final bool selected;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: selected ? c.primaryContainer : c.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIcon(
                icon,
                size: 22,
                color: onTap == null ? c.outline : c.primary,
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: onTap == null ? c.outline : c.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
