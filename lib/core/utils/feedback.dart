import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../widgets/app_sheet.dart';

void notice(String message) {
  if (Get.context == null && Get.overlayContext == null) return;
  Get.rawSnackbar(
    message: message,
    duration: const Duration(seconds: 3),
    snackPosition: SnackPosition.BOTTOM,
    margin: const EdgeInsets.all(12),
    borderRadius: 12,
  );
}

Future<String?> askText(
  String title, {
  String initial = '',
  bool multiline = false,
}) => showAppSheet<String>(
  title,
  _TextInput(title: title, initial: initial, multiline: multiline),
);

class _TextInput extends StatefulWidget {
  const _TextInput({
    required this.title,
    required this.initial,
    required this.multiline,
  });
  final String title, initial;
  final bool multiline;
  @override
  State<_TextInput> createState() => _TextInputState();
}

class _TextInputState extends State<_TextInput> {
  late final input = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      TextField(
        controller: input,
        autofocus: true,
        maxLines: widget.multiline ? 4 : 1,
        decoration: InputDecoration(labelText: widget.title),
        onSubmitted:
            widget.multiline ? null : (value) => Get.back(result: value),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          const Spacer(),
          FilledButton(
            onPressed: () => Get.back(result: input.text),
            child: const Text('Save'),
          ),
        ],
      ),
    ],
  );
}
