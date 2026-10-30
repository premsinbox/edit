import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/widgets/app_sheet.dart';
import '../../domain/entities/project.dart';
import '../../data/services/code_service.dart';
import 'data_sheet_controller.dart';

Future<void> openCodeSource(DataSheetController c, String mode) async {
  final original = c.flow.p;
  final result = await showAppSheet<Map<String, dynamic>>(
    mode == 'paste' ? 'Paste a list' : 'Auto sequence',
    _SourceForm(mode: mode),
  );
  if (result == null ||
      c.isClosed ||
      !identical(c.flow.project.value, original)) {
    return;
  }
  c.replaceData(
    List<String>.from(result['headers']),
    (result['rows'] as List)
        .map((r) => Recipient.fromJson(Map<String, dynamic>.from(r)))
        .toList(),
    mode == 'paste' ? 'Pasted list' : 'Sequence',
  );
}

class _SourceForm extends StatefulWidget {
  const _SourceForm({required this.mode});
  final String mode;
  @override
  State<_SourceForm> createState() => _SourceFormState();
}

class _SourceFormState extends State<_SourceForm> {
  final text = TextEditingController(),
      prefix = TextEditingController(),
      start = TextEditingController(text: '1'),
      count = TextEditingController(text: '1000'),
      padding = TextEditingController(text: '0');
  bool busy = false;
  String? error;
  @override
  void dispose() {
    for (final c in [text, prefix, start, count, padding]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await compute(makeCodeRows, {
        'mode': widget.mode,
        'text': text.text,
        'prefix': prefix.text,
        'start': start.text,
        'count': int.tryParse(count.text) ?? 0,
        'padding': int.tryParse(padding.text) ?? -1,
      });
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
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'This replaces the current dataset and page-specific edits. The master design stays available.',
      ),
      const SizedBox(height: 16),
      if (widget.mode == 'paste')
        TextField(
          key: const ValueKey('code-pasted-list'),
          controller: text,
          minLines: 4,
          maxLines: 8,
          decoration: const InputDecoration(
            labelText: 'One value per line',
            hintText: 'https://example.com/001\nhttps://example.com/002',
          ),
        )
      else ...[
        TextField(
          controller: prefix,
          decoration: const InputDecoration(
            labelText: 'Prefix (optional)',
            hintText: 'ITEM-',
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: start,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Start'),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextField(
                key: const ValueKey('sequence-count'),
                controller: count,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Count'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: padding,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Minimum digits',
            helperText: 'Use 6 for 000001. Use 0 for no padding.',
          ),
        ),
      ],
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: busy ? null : submit,
        child: Text(busy ? 'Preparing data…' : 'Use data'),
      ),
    ],
  );
}
