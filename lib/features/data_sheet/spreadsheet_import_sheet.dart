import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/option_pill.dart';
import '../../domain/entities/project.dart';
import '../../data/services/spreadsheet_service.dart';

Future<(List<String>, List<Recipient>)?> openSpreadsheetImport(
  Map<String, List<List<String>>> sheets,
) => showAppSheet<(List<String>, List<Recipient>)>(
  'Import spreadsheet',
  SpreadsheetImportSheet(sheets: sheets),
);

class SpreadsheetImportSheet extends StatefulWidget {
  const SpreadsheetImportSheet({
    super.key,
    required this.sheets,
    this.convert = SpreadsheetService.mergeAsync,
  });
  final Map<String, List<List<String>>> sheets;
  final Future<(List<String>, List<Recipient>)> Function(
    Map<String, List<List<String>>>,
    List<String>,
    Map<String, int>,
  )
  convert;
  @override
  State<SpreadsheetImportSheet> createState() => _SpreadsheetImportSheetState();
}

class _SpreadsheetImportSheetState extends State<SpreadsheetImportSheet> {
  String mode = 'single';
  late String sheet = widget.sheets.keys.first;
  final selected = <String>{};
  final headers = <String, int>{};
  String? error;
  bool importing = false;
  bool hasData(String name) =>
      widget.sheets[name]!.any((r) => r.any((v) => v.trim().isNotEmpty));
  List<String> get chosen =>
      mode == 'all'
          ? widget.sheets.keys.toList()
          : mode == 'single'
          ? [sheet]
          : widget.sheets.keys.where(selected.contains).toList();
  Future<void> submit() async {
    if (importing) return;
    setState(() {
      importing = true;
      error = null;
    });
    try {
      final result = await widget.convert(widget.sheets, chosen, headers);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Get.back(result: result);
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e.toString().replaceFirst('FormatException: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        runSpacing: 8,
        children: [
          for (final entry
              in {
                'single': 'One worksheet',
                'selected': 'Selected sheets',
                'all': 'All sheets',
              }.entries)
            OptionPill(
              label: entry.value,
              selected: mode == entry.key,
              onTap:
                  importing
                      ? null
                      : () => setState(() {
                        mode = entry.key;
                        error = null;
                      }),
              compact: true,
            ),
        ],
      ),
      const SizedBox(height: 12),
      if (mode == 'single')
        DropdownButtonFormField<String>(
          initialValue: sheet,
          icon: const AppIcon('down'),
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Worksheet'),
          items: [
            for (final name in widget.sheets.keys)
              DropdownMenuItem(value: name, child: Text(name)),
          ],
          onChanged:
              importing
                  ? null
                  : (v) => setState(() {
                    sheet = v!;
                    error = null;
                  }),
        ),
      if (mode == 'selected')
        for (final name in widget.sheets.keys)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(name),
            subtitle: Text(
              hasData(name)
                  ? '${widget.sheets[name]!.length} rows including headers'
                  : 'Blank worksheet',
            ),
            value: selected.contains(name),
            onChanged:
                importing
                    ? null
                    : (v) => setState(() {
                      v == true ? selected.add(name) : selected.remove(name);
                      error = null;
                    }),
          ),
      if (mode != 'single')
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Matches columns by name, keeps workbook order and skips blank sheets.',
          ),
        ),
      for (final name in chosen.where(hasData))
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: TextFormField(
            key: ValueKey('header-row-$name'),
            initialValue: '${(headers[name] ?? 0) + 1}',
            enabled: !importing,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Header row · $name',
              helperText: 'Rows below this header will be imported',
            ),
            onChanged:
                (v) => setState(() {
                  headers[name] = (int.tryParse(v) ?? 0) - 1;
                  error = null;
                }),
          ),
        ),
      if (mode == 'single') ...[
        const SizedBox(height: 12),
        Text('Preview · $sheet', style: Theme.of(context).textTheme.titleSmall),
        for (final row in widget.sheets[sheet]!
            .skip((headers[sheet] ?? 0).clamp(0, widget.sheets[sheet]!.length))
            .take(4))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              row.join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: importing || chosen.isEmpty ? null : submit,
        child: Text(importing ? 'Importing…' : 'Import data'),
      ),
    ],
  );
}
