import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/utils/page_selection.dart';
import '../../domain/entities/project.dart';
import '../ads/ad_placements.dart';
import '../ads/ad_policy.dart';

Future<Set<String>?> openPagePicker(
  List<Recipient> rows,
  Set<String> selected, {
  String title = 'Choose pages',
}) => showAppSheet<Set<String>>(
  title,
  _PagePicker(rows: rows, selected: selected),
  scrollable: false,
);

class _PagePicker extends StatefulWidget {
  const _PagePicker({required this.rows, required this.selected});
  final List<Recipient> rows;
  final Set<String> selected;
  @override
  State<_PagePicker> createState() => _PagePickerState();
}

class _PagePickerState extends State<_PagePicker> {
  late final selected = widget.selected.intersection(
    widget.rows.map((r) => r.id).toSet(),
  );
  final range = TextEditingController();
  String? error;
  @override
  void dispose() {
    range.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder:
        (context, limits) => SizedBox(
          height: math.min(
            math.min(560.0, 180.0 + widget.rows.length * 60),
            limits.maxHeight,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  TextButton(
                    onPressed:
                        () => setState(
                          () => selected.addAll(widget.rows.map((r) => r.id)),
                        ),
                    child: const Text('Select all'),
                  ),
                  TextButton(
                    onPressed: () => setState(selected.clear),
                    child: const Text('Clear'),
                  ),
                  const Spacer(),
                  Text('${selected.length} selected'),
                ],
              ),
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextField(
                              key: const ValueKey('export-page-range'),
                              controller: range,
                              keyboardType: TextInputType.text,
                              decoration: InputDecoration(
                                labelText: 'Page numbers or ranges',
                                hintText: '1-3, 5',
                                errorText: error,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              try {
                                final indices = PageSelection.parse(
                                  range.text,
                                  widget.rows.length,
                                );
                                setState(() {
                                  selected
                                    ..clear()
                                    ..addAll(
                                      indices.map((i) => widget.rows[i].id),
                                    );
                                  error = null;
                                });
                              } catch (e) {
                                setState(
                                  () =>
                                      error = e.toString().replaceFirst(
                                        'FormatException: ',
                                        '',
                                      ),
                                );
                              }
                            },
                            child: const Text('Apply'),
                          ),
                        ],
                      ),
                    ),
                    Builder(builder: (context) {
                      final ads = AdListIndex(
                        widget.rows.length,
                        adPositions:
                            adPlacementsEnabled ? const [1, 3] : const [],
                      );
                      return SliverList.builder(
                        itemCount: ads.count,
                        itemBuilder: (context, index) {
                          if (ads.isAd(index)) {
                            return SponsoredCard(
                              key: ValueKey('page-picker-$index'),
                              placement: 'page-picker-$index',
                            );
                          }
                          final dataIdx = ads.dataIndex(index);
                          final row = widget.rows[dataIdx];
                          return CheckboxListTile(
                            key: ValueKey('export-page-${row.id}'),
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${dataIdx + 1}. ${row.cells.values.firstOrNull ?? 'Page'}',
                            ),
                            value: selected.contains(row.id),
                            onChanged:
                                (v) => setState(() {
                                  v == true
                                      ? selected.add(row.id)
                                      : selected.remove(row.id);
                                }),
                          );
                        },
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed:
                      selected.isEmpty
                          ? null
                          : () => Get.back(result: Set<String>.of(selected)),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
  );
}
