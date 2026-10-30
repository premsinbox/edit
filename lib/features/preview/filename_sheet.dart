import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/widgets/app_icon.dart';
import 'package:get/get.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/option_pill.dart';
import '../../core/utils/output_names.dart';
import '../../domain/entities/project.dart';
import '../../data/services/certificate_renderer.dart';
import '../editor/project_flow_controller.dart';

Future<void> openFilenameSheet(ProjectFlowController flow) async {
  await showAppSheet(
    'Filenames',
    _FilenameEditor(flow: flow),
    scrollable: false,
  );
}

class _FilenameEditor extends StatefulWidget {
  const _FilenameEditor({required this.flow});
  final ProjectFlowController flow;
  @override
  State<_FilenameEditor> createState() => _FilenameEditorState();
}

class _FilenameEditorState extends State<_FilenameEditor> {
  late final original = widget.flow.p;
  late final draft = Project.fromJson(original.toJson());
  late final base = TextEditingController(
    text:
        draft.filenameBase.isEmpty
            ? OutputNames.base(draft)
            : draft.filenameBase,
  );
  @override
  void initState() {
    super.initState();
    if (!draft.headers.contains(draft.filenameColumn)) {
      draft.filenameColumn = draft.headers.firstOrNull ?? '';
    }
  }

  @override
  void dispose() {
    base.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = draft.activeRows, names = OutputNames.all(draft);
    return LayoutBuilder(
      builder:
          (context, limits) => SizedBox(
            height: math.min(620.0, limits.maxHeight),
            child: Column(
              children: [
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              runSpacing: 8,
                              children: [
                                for (final e
                                    in {
                                      'column': 'Column name',
                                      'auto': 'Auto',
                                      'custom': 'Custom',
                                    }.entries)
                                  OptionPill(
                                    label: e.value,
                                    selected: draft.filenameMode == e.key,
                                    onTap:
                                        () => setState(
                                          () => draft.filenameMode = e.key,
                                        ),
                                    compact: true,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            if (draft.filenameMode == 'column')
                              DropdownButtonFormField<String>(
                                icon: const AppIcon('down', size: 18),
                                key: ValueKey(draft.filenameColumn),
                                initialValue:
                                    draft.headers.contains(draft.filenameColumn)
                                        ? draft.filenameColumn
                                        : null,
                                decoration: const InputDecoration(
                                  labelText: 'Use this column as the filename',
                                ),
                                isExpanded: true,
                                items: [
                                  for (final h in draft.headers)
                                    DropdownMenuItem(value: h, child: Text(h)),
                                ],
                                onChanged:
                                    (v) => setState(
                                      () => draft.filenameColumn = v ?? '',
                                    ),
                              ),
                            if (draft.filenameMode == 'auto')
                              TextField(
                                key: const ValueKey('filename-static-name'),
                                controller: base,
                                decoration: InputDecoration(
                                  labelText: 'Static name',
                                  hintText: 'e.g. Image',
                                  floatingLabelBehavior:
                                      FloatingLabelBehavior.always,
                                  prefixIcon: const Padding(
                                    padding: EdgeInsets.all(12),
                                    child: AppIcon('file'),
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color:
                                          Theme.of(context).colorScheme.outline,
                                    ),
                                  ),
                                  helperText:
                                      'Image → Image 1, Image 2, Image 3…',
                                ),
                                onChanged:
                                    (v) =>
                                        setState(() => draft.filenameBase = v),
                              ),
                            const SizedBox(height: 14),
                            Text(
                              '${rows.length} generated images',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            const Text(
                              'Extensions are added automatically.',
                              style: TextStyle(fontSize: 11),
                            ),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                      SliverList.separated(
                        itemCount: rows.length,
                        separatorBuilder: (_, __) => const Divider(height: 16),
                        itemBuilder: (context, index) {
                          final row = rows[index], label = names[row.id]!;
                          return Row(
                            children: [
                              SizedBox(
                                width: 24,
                                child: Text(
                                  '${index + 1}',
                                  style:
                                      Theme.of(context).textTheme.labelMedium,
                                ),
                              ),
                              SizedBox(
                                width: 62,
                                height: 48,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: CertificateThumbnail(
                                    project: widget.flow.p,
                                    row: row,
                                    index: index,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child:
                                    draft.filenameMode == 'custom'
                                        ? TextFormField(
                                          key: ValueKey(
                                            'custom-filename-${row.id}',
                                          ),
                                          initialValue:
                                              draft.customFilenames[row.id] ??
                                              label,
                                          decoration: InputDecoration(
                                            labelText: 'Filename ${index + 1}',
                                            isDense: true,
                                          ),
                                          onChanged:
                                              (v) =>
                                                  draft.customFilenames[row
                                                          .id] =
                                                      v,
                                        )
                                        : Text(
                                          label,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 12)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed:
                        draft.filenameMode == 'column' && draft.headers.isEmpty
                            ? null
                            : () {
                              if (!identical(
                                widget.flow.project.value,
                                original,
                              )) {
                                Get.back();
                                return;
                              }
                              widget.flow.change(() {
                                final p = widget.flow.p;
                                p.filenameMode = draft.filenameMode;
                                p.filenameColumn = draft.filenameColumn;
                                p.filenameBase = base.text.trim();
                                p.customFilenames = Map.of(
                                  draft.customFilenames,
                                );
                              });
                              Get.back();
                            },
                    child: const Text('Apply filenames'),
                  ),
                ),
              ],
            ),
          ),
    );
  }
}
