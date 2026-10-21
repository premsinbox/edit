import 'package:flutter/material.dart';
import 'package:get/get.dart';

void notice(String message) {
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
}) async {
  final input = TextEditingController(text: initial);
  final result = await Get.dialog<String>(
    AlertDialog(
      title: Text(title),
      content: TextField(
        controller: input,
        autofocus: true,
        maxLines: multiline ? 4 : 1,
      ),
      actions: [
        TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Get.back(result: input.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  // Dialog's reverse transition may still read its controller.
  Future.delayed(const Duration(seconds: 1), input.dispose);
  return result;
}
