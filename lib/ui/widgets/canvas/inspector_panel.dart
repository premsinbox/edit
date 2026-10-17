import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../bloc/project/project_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/fonts/font_manager.dart';
import '../../../data/models/certificate_element.dart';
import '../../editor/signature_screen.dart';

class InspectorPanel extends GetView<ProjectController> {
  const InspectorPanel({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final element = controller.selectedElement;
      final content =
          element == null
              ? _insertPanel(context)
              : _editPanel(context, element);
      if (compact) {
        return Material(
          elevation: 8,
          color: Theme.of(context).colorScheme.surface,
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: content,
              ),
            ),
          ),
        );
      }
      return Card(
        margin: EdgeInsets.zero,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: content,
        ),
      );
    });
  }

  Widget _insertPanel(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Add element', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _ToolButton(
                icon: Icons.text_fields,
                label: 'Text',
                onTap: () => controller.addText(),
              ),
              _ToolButton(
                icon: Icons.image_outlined,
                label: 'Image',
                onTap: controller.addImageElement,
              ),
              _ToolButton(
                icon: Icons.qr_code_2,
                label: 'QR code',
                onTap: controller.addQr,
              ),
              _ToolButton(
                icon: Icons.draw_outlined,
                label: 'Signature',
                onTap: () => Get.to(() => const SignatureScreen()),
              ),
              _ToolButton(
                icon: Icons.check,
                label: 'Done',
                onTap: () => controller.setStep(ProjectStep.export),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text('Column chips', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final header in controller.headers.where(
              (item) => item != 'Bg',
            ))
              ActionChip(
                avatar: const Icon(Icons.add, size: 16),
                label: Text(header),
                onPressed: () => controller.addText('{$header}'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _editPanel(BuildContext context, CertificateElement element) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _titleFor(element.type),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Done',
              onPressed: () => controller.selectElement(null),
              icon: const Icon(Icons.check),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (element.type == CertificateElementType.text) _textTools(element),
        if (element.type == CertificateElementType.qr) _qrTools(element),
        if (element.type == CertificateElementType.image) _imageTools(element),
        if (element.type == CertificateElementType.signature)
          _signatureTools(element),
        const Divider(height: 24),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: controller.promoteSelectedToMaster,
              icon: const Icon(Icons.public),
              label: const Text('Apply to all pages'),
            ),
            OutlinedButton.icon(
              onPressed: controller.resetSelectedToMaster,
              icon: const Icon(Icons.restore),
              label: const Text('Reset to master'),
            ),
            OutlinedButton.icon(
              onPressed: controller.resetPage,
              icon: const Icon(Icons.layers_clear),
              label: const Text('Reset this page'),
            ),
            OutlinedButton.icon(
              onPressed: controller.deleteSelected,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _textTools(CertificateElement element) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          initialValue: element.template,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Template text'),
          onChanged:
              (value) => controller.updateSelected(
                (item) => item.copyWith(template: value),
              ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final token in const [
              '{#}',
              '{today}',
              '{Name|upper}',
              '{Name|title}',
              '{Date|dd MMM yyyy}',
            ])
              ActionChip(
                label: Text(token),
                onPressed:
                    () => controller.updateSelected(
                      (item) =>
                          item.copyWith(template: '${item.template}$token'),
                    ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue:
              FontManager.bundledFonts.contains(element.fontFamily)
                  ? element.fontFamily
                  : FontManager.bundledFonts.first,
          decoration: const InputDecoration(labelText: 'Font'),
          items: [
            for (final font in FontManager.bundledFonts)
              DropdownMenuItem(value: font, child: Text(font)),
          ],
          onChanged: (value) {
            if (value != null) {
              controller.updateSelected(
                (item) => item.copyWith(fontFamily: value),
              );
            }
          },
        ),
        TextButton.icon(
          onPressed: controller.uploadFont,
          icon: const Icon(Icons.upload_file),
          label: const Text('Upload custom font'),
        ),
        Row(
          children: [
            Expanded(
              child: Slider(
                value: element.fontSize,
                min: 8,
                max: 140,
                divisions: 132,
                label: element.fontSize.round().toString(),
                onChanged:
                    (value) => controller.updateSelected(
                      (item) => item.copyWith(fontSize: value),
                    ),
              ),
            ),
            SizedBox(
              width: 48,
              child: Text(element.fontSize.round().toString()),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              selected: element.bold,
              label: const Text('Bold'),
              onSelected:
                  (_) => controller.updateSelected(
                    (item) => item.copyWith(bold: !item.bold),
                  ),
            ),
            FilterChip(
              selected: element.italic,
              label: const Text('Italic'),
              onSelected:
                  (_) => controller.updateSelected(
                    (item) => item.copyWith(italic: !item.italic),
                  ),
            ),
            FilterChip(
              selected: element.underline,
              label: const Text('Underline'),
              onSelected:
                  (_) => controller.updateSelected(
                    (item) => item.copyWith(underline: !item.underline),
                  ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _AlignmentButtons(element),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            for (final color in AppConstants.swatches)
              InkWell(
                onTap:
                    () => controller.updateSelected(
                      (item) => item.copyWith(color: Color(color)),
                    ),
                borderRadius: BorderRadius.circular(999),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: Color(color),
                  child:
                      color == element.color.toARGB32()
                          ? const Icon(Icons.check, size: 16)
                          : null,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _qrTools(CertificateElement element) {
    return TextFormField(
      initialValue: element.template,
      decoration: const InputDecoration(
        labelText: 'QR template',
        helperText: 'Example: https://site/verify/{CertID}',
      ),
      onChanged:
          (value) => controller.updateSelected(
            (item) => item.copyWith(template: value),
          ),
    );
  }

  Widget _imageTools(CertificateElement element) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Slider(
          value: element.opacity,
          min: .1,
          max: 1,
          label: '${(element.opacity * 100).round()}%',
          onChanged:
              (value) => controller.updateSelected(
                (item) => item.copyWith(opacity: value),
              ),
        ),
        Text(
          'Use the Images step for background flip, crop and effects.',
          style: Get.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _signatureTools(CertificateElement element) {
    return OutlinedButton.icon(
      onPressed: () => Get.to(() => const SignatureScreen()),
      icon: const Icon(Icons.draw_outlined),
      label: const Text('Handwrite again'),
    );
  }

  String _titleFor(CertificateElementType type) {
    return switch (type) {
      CertificateElementType.text => 'Text editor',
      CertificateElementType.image => 'Image editor',
      CertificateElementType.qr => 'QR code editor',
      CertificateElementType.signature => 'Signature editor',
    };
  }
}

class _AlignmentButtons extends GetView<ProjectController> {
  const _AlignmentButtons(this.element);

  final CertificateElement element;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<TextAlign>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
          value: TextAlign.left,
          icon: Icon(Icons.format_align_left),
        ),
        ButtonSegment(
          value: TextAlign.center,
          icon: Icon(Icons.format_align_center),
        ),
        ButtonSegment(
          value: TextAlign.right,
          icon: Icon(Icons.format_align_right),
        ),
        ButtonSegment(
          value: TextAlign.justify,
          icon: Icon(Icons.format_align_justify),
        ),
      ],
      selected: {element.horizontalAlign},
      onSelectionChanged:
          (value) => controller.updateSelected(
            (item) => item.copyWith(horizontalAlign: value.first),
          ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 82,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon),
              const SizedBox(height: 6),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}
