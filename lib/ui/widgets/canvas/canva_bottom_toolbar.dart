import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../bloc/project/project_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/fonts/font_manager.dart';
import '../../../data/models/certificate_element.dart';
import '../../editor/signature_screen.dart';
import '../../../data/models/background_image_model.dart';
import 'image_crop_editor.dart';
import 'page_scope_bar.dart';

enum _SubPanel {
  none,
  crop,
  variables,
  zoom,
  edit,
  font,
  textStyles,
  fontSize,
  color,
  format,
  spacing,
  effects,
  transparency,
  flip,
  fit,
  imageEffects,
  layers,
  position,
  nudge,
  more,
  pageSwitcher,
}

enum _ToolCategory { add, text, image, arrange, pages, view }

class CanvaBottomToolbar extends StatefulWidget {
  const CanvaBottomToolbar({super.key, this.availableHeight = 600});

  final double availableHeight;

  @override
  State<CanvaBottomToolbar> createState() => _CanvaBottomToolbarState();
}

class _CanvaBottomToolbarState extends State<CanvaBottomToolbar> {
  _SubPanel _activeSubPanel = _SubPanel.none;
  String? _lastSelectedId;
  _ToolCategory _category = _ToolCategory.add;
  final _textController = TextEditingController();

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  ProjectController get controller => Get.find<ProjectController>();

  void _toggleSubPanel(_SubPanel panel) {
    setState(() {
      _activeSubPanel = (_activeSubPanel == panel) ? _SubPanel.none : panel;
    });
  }

  void _closeSubPanel() {
    setState(() {
      _activeSubPanel = _SubPanel.none;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final element = controller.selectedElement;
      if (controller.selectedElementId.value != _lastSelectedId) {
        _lastSelectedId = controller.selectedElementId.value;
        _activeSubPanel = _SubPanel.none;
        if (element != null) {
          _category =
              element.type == CertificateElementType.text
                  ? _ToolCategory.text
                  : _ToolCategory.image;
        }
      }
      if (element != null && _textController.text != element.template) {
        _textController.value = TextEditingValue(
          text: element.template,
          selection: TextSelection.collapsed(offset: element.template.length),
        );
      }
      final compact = widget.availableHeight < 440;
      final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
      return Material(
        elevation: 12,
        color: Theme.of(context).colorScheme.surface,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_activeSubPanel != _SubPanel.none) _buildSubPanel(element),
            if (!keyboard)
              SizedBox(
                height: compact ? 68 : 80,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(children: [
                    _ToolbarItem(
                      icon: controller.scope.value == EditScope.allPages ? Icons.public : Icons.looks_one_outlined,
                      label: controller.scope.value == EditScope.allPages ? 'All pages' : 'Page ${controller.selectedPage.value + 1} only',
                      selected: _activeSubPanel == _SubPanel.pageSwitcher,
                      onTap: () => _toggleSubPanel(_SubPanel.pageSwitcher),
                    ),
                    _categoryTools(element),
                  ]),
                ),
              ),
            if (!keyboard && (!compact || _activeSubPanel == _SubPanel.none))
              Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                ),
                height: compact ? 80 : 88,
                child: SingleChildScrollView(
                  key: const ValueKey('tool-categories'),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      for (final item in const [
                        (_ToolCategory.add, Icons.add_circle_outline, 'Add'),
                        (_ToolCategory.text, Icons.text_fields, 'Text'),
                        (_ToolCategory.image, Icons.image_outlined, 'Image'),
                        (
                          _ToolCategory.arrange,
                          Icons.layers_outlined,
                          'Arrange',
                        ),
                        (
                          _ToolCategory.pages,
                          Icons.auto_stories_outlined,
                          'Pages',
                        ),
                        (_ToolCategory.view, Icons.zoom_in, 'View'),
                      ])
                        _ToolbarItem(
                          icon: item.$2,
                          label: item.$3,
                          large: true,
                          selected: _category == item.$1,
                          onTap:
                              () => setState(() {
                                FocusScope.of(context).unfocus();
                                _category = item.$1;
                                _activeSubPanel = _SubPanel.none;
                              }),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _categoryTools(CertificateElement? element) {
    switch (_category) {
      case _ToolCategory.add:
        return Row(
          children: [
            _ToolbarItem(
              icon: Icons.title,
              label: 'Add text',
              onTap: () => controller.addText(),
            ),
            _ToolbarItem(
              icon: Icons.add_photo_alternate_outlined,
              label: 'Add image',
              onTap: controller.addImageElement,
            ),
            _ToolbarItem(
              icon: Icons.data_object,
              label: 'Variables',
              onTap: () => _toggleSubPanel(_SubPanel.variables),
            ),
            _ToolbarItem(
              icon: Icons.draw_outlined,
              label: 'Signature',
              onTap: () => Get.to(() => const SignatureScreen()),
            ),
            _ToolbarItem(
              icon: Icons.qr_code_2,
              label: 'QR code',
              onTap: controller.addQr,
            ),
          ],
        );
      case _ToolCategory.text:
        return element != null &&
                (element.type == CertificateElementType.text ||
                    element.type == CertificateElementType.qr)
            ? (element.type == CertificateElementType.text
                ? _buildTextToolbar(element)
                : _buildQrToolbar(element))
            : Row(
              children: [
                _ToolbarItem(
                  icon: Icons.title,
                  label: 'Add text',
                  onTap: () => controller.addText(),
                ),
                _ToolbarItem(
                  icon: Icons.data_object,
                  label: 'Variables',
                  onTap: () => _toggleSubPanel(_SubPanel.variables),
                ),
              ],
            );
      case _ToolCategory.image:
        return element != null && element.type == CertificateElementType.image
            ? _buildImageToolbar(element)
            : element != null &&
                element.type == CertificateElementType.signature
            ? _buildSignatureToolbar(element)
            : Row(
              children: [
                _ToolbarItem(
                  icon: Icons.add_photo_alternate_outlined,
                  label: 'Add image',
                  onTap: controller.addImageElement,
                ),
              ],
            );
      case _ToolCategory.arrange:
        return Row(
          children: [
            for (final item in const [
              (_SubPanel.position, Icons.align_horizontal_center, 'Position'),
              (_SubPanel.nudge, Icons.open_with, 'Nudge'),
              (_SubPanel.layers, Icons.layers_outlined, 'Layers'),
              (_SubPanel.more, Icons.more_horiz, 'Options'),
            ])
              _ToolbarItem(
                icon: item.$2,
                label: item.$3,
                selected: _activeSubPanel == item.$1,
                onTap: () => _toggleSubPanel(item.$1),
              ),
          ],
        );
      case _ToolCategory.pages:
        return Row(
          children: [
            _ToolbarItem(
              icon: Icons.auto_stories_outlined,
              label:
                  'Page ${controller.selectedPage.value + 1} / ${controller.activeRows.length}',
              onTap: () => _toggleSubPanel(_SubPanel.pageSwitcher),
            ),
            _ToolbarItem(
              icon:
                  controller.scope.value == EditScope.allPages
                      ? Icons.public
                      : Icons.looks_one_outlined,
              label:
                  controller.scope.value == EditScope.allPages
                      ? 'All pages'
                      : 'This page',
              onTap:
                  () =>
                      controller.scope.value =
                          controller.scope.value == EditScope.allPages
                              ? EditScope.thisPageOnly
                              : EditScope.allPages,
            ),
            if (element != null)
              _ToolbarItem(
                icon: Icons.copy_all_outlined,
                label: 'Apply to all',
                onTap: controller.promoteSelectedToMaster,
              ),
          ],
        );
      case _ToolCategory.view:
        return Row(
          children: [
            _ToolbarItem(
              icon: Icons.zoom_in,
              label: '${(controller.zoom.value * 100).round()}%',
              onTap: () => _toggleSubPanel(_SubPanel.zoom),
            ),
            _ToolbarItem(
              icon: Icons.fit_screen,
              label: 'Fit canvas',
              onTap: controller.fitCanvas,
            ),
            _ToolbarItem(
              icon: Icons.deselect,
              label: 'Deselect',
              onTap: () => controller.selectElement(null),
            ),
          ],
        );
    }
  }

  Widget _buildTextToolbar(CertificateElement element) {
    return Row(
      children: [
        _ToolbarItem(
          icon: Icons.copy_all_outlined,
          label: 'Apply to all',
          onTap: controller.promoteSelectedToMaster,
        ),
        _ToolbarItem(
          icon: Icons.keyboard_outlined,
          label: 'Edit',
          selected: _activeSubPanel == _SubPanel.edit,
          onTap: () => _toggleSubPanel(_SubPanel.edit),
        ),
        _ToolbarItem(
          icon: Icons.font_download_outlined,
          label: 'Font',
          selected: _activeSubPanel == _SubPanel.font,
          onTap: () => _toggleSubPanel(_SubPanel.font),
        ),
        _ToolbarItem(
          icon: Icons.text_fields_outlined,
          label: 'Text styles',
          selected: _activeSubPanel == _SubPanel.textStyles,
          onTap: () => _toggleSubPanel(_SubPanel.textStyles),
        ),
        _ToolbarItem(
          icon: Icons.format_size,
          label: 'Font size',
          selected: _activeSubPanel == _SubPanel.fontSize,
          onTap: () => _toggleSubPanel(_SubPanel.fontSize),
        ),
        _ToolbarItem(
          icon: Icons.format_color_text,
          label: 'Color',
          selected: _activeSubPanel == _SubPanel.color,
          onTap: () => _toggleSubPanel(_SubPanel.color),
        ),
        _ToolbarItem(
          icon: Icons.format_align_center,
          label: 'Format',
          selected: _activeSubPanel == _SubPanel.format,
          onTap: () => _toggleSubPanel(_SubPanel.format),
        ),
        _ToolbarItem(
          icon: Icons.space_bar,
          label: 'Spacing',
          selected: _activeSubPanel == _SubPanel.spacing,
          onTap: () => _toggleSubPanel(_SubPanel.spacing),
        ),
        _ToolbarItem(
          icon: Icons.auto_awesome,
          label: 'Effects',
          selected: _activeSubPanel == _SubPanel.effects,
          onTap: () => _toggleSubPanel(_SubPanel.effects),
        ),
        _ToolbarItem(
          icon: Icons.opacity,
          label: 'Transparency',
          selected: _activeSubPanel == _SubPanel.transparency,
          onTap: () => _toggleSubPanel(_SubPanel.transparency),
        ),
        _ToolbarItem(
          icon: Icons.layers_outlined,
          label: 'Layers',
          selected: _activeSubPanel == _SubPanel.layers,
          onTap: () => _toggleSubPanel(_SubPanel.layers),
        ),
        _ToolbarItem(
          icon: Icons.align_horizontal_center,
          label: 'Position',
          selected: _activeSubPanel == _SubPanel.position,
          onTap: () => _toggleSubPanel(_SubPanel.position),
        ),
        _ToolbarItem(
          icon: Icons.open_with,
          label: 'Nudge',
          selected: _activeSubPanel == _SubPanel.nudge,
          onTap: () => _toggleSubPanel(_SubPanel.nudge),
        ),
        _ToolbarItem(
          icon: Icons.more_horiz,
          label: 'More',
          selected: _activeSubPanel == _SubPanel.more,
          onTap: () => _toggleSubPanel(_SubPanel.more),
        ),
      ],
    );
  }

  Widget _buildImageToolbar(CertificateElement element) {
    return Row(
      children: [
        _ToolbarItem(
          icon: Icons.crop,
          label: 'Crop',
          selected: _activeSubPanel == _SubPanel.crop,
          onTap: () => _toggleSubPanel(_SubPanel.crop),
        ),
        _ToolbarItem(
          icon: Icons.copy_all_outlined,
          label: 'Apply to all',
          onTap: controller.promoteSelectedToMaster,
        ),
        _ToolbarItem(
          icon: Icons.swap_horiz,
          label: 'Replace',
          onTap: controller.replaceSelectedImage,
        ),
        _ToolbarItem(
          icon: Icons.flip,
          label: 'Flip',
          selected: _activeSubPanel == _SubPanel.flip,
          onTap: () => _toggleSubPanel(_SubPanel.flip),
        ),
        _ToolbarItem(
          icon: Icons.aspect_ratio,
          label: 'Fit',
          selected: _activeSubPanel == _SubPanel.fit,
          onTap: () => _toggleSubPanel(_SubPanel.fit),
        ),
        _ToolbarItem(
          icon: Icons.opacity,
          label: 'Transparency',
          selected: _activeSubPanel == _SubPanel.transparency,
          onTap: () => _toggleSubPanel(_SubPanel.transparency),
        ),
        _ToolbarItem(
          icon: Icons.layers_outlined,
          label: 'Layers',
          selected: _activeSubPanel == _SubPanel.layers,
          onTap: () => _toggleSubPanel(_SubPanel.layers),
        ),
        _ToolbarItem(
          icon: Icons.align_horizontal_center,
          label: 'Position',
          selected: _activeSubPanel == _SubPanel.position,
          onTap: () => _toggleSubPanel(_SubPanel.position),
        ),
        _ToolbarItem(
          icon: Icons.open_with,
          label: 'Nudge',
          selected: _activeSubPanel == _SubPanel.nudge,
          onTap: () => _toggleSubPanel(_SubPanel.nudge),
        ),
        _ToolbarItem(
          icon: Icons.more_horiz,
          label: 'More',
          selected: _activeSubPanel == _SubPanel.more,
          onTap: () => _toggleSubPanel(_SubPanel.more),
        ),
      ],
    );
  }

  Widget _buildQrToolbar(CertificateElement element) {
    return Row(
      children: [
        _ToolbarItem(
          icon: Icons.edit_note,
          label: 'Edit URL',
          selected: _activeSubPanel == _SubPanel.edit,
          onTap: () => _toggleSubPanel(_SubPanel.edit),
        ),
        _ToolbarItem(
          icon: Icons.layers_outlined,
          label: 'Layers',
          selected: _activeSubPanel == _SubPanel.layers,
          onTap: () => _toggleSubPanel(_SubPanel.layers),
        ),
        _ToolbarItem(
          icon: Icons.align_horizontal_center,
          label: 'Position',
          selected: _activeSubPanel == _SubPanel.position,
          onTap: () => _toggleSubPanel(_SubPanel.position),
        ),
        _ToolbarItem(
          icon: Icons.open_with,
          label: 'Nudge',
          selected: _activeSubPanel == _SubPanel.nudge,
          onTap: () => _toggleSubPanel(_SubPanel.nudge),
        ),
        _ToolbarItem(
          icon: Icons.delete_outline,
          label: 'Delete',
          onTap: controller.deleteSelected,
        ),
      ],
    );
  }

  Widget _buildSignatureToolbar(CertificateElement element) {
    return Row(
      children: [
        _ToolbarItem(
          icon: Icons.draw_outlined,
          label: 'Handwrite',
          onTap: () => Get.to(() => const SignatureScreen()),
        ),
        _ToolbarItem(
          icon: Icons.opacity,
          label: 'Transparency',
          selected: _activeSubPanel == _SubPanel.transparency,
          onTap: () => _toggleSubPanel(_SubPanel.transparency),
        ),
        _ToolbarItem(
          icon: Icons.layers_outlined,
          label: 'Layers',
          selected: _activeSubPanel == _SubPanel.layers,
          onTap: () => _toggleSubPanel(_SubPanel.layers),
        ),
        _ToolbarItem(
          icon: Icons.align_horizontal_center,
          label: 'Position',
          selected: _activeSubPanel == _SubPanel.position,
          onTap: () => _toggleSubPanel(_SubPanel.position),
        ),
        _ToolbarItem(
          icon: Icons.open_with,
          label: 'Nudge',
          selected: _activeSubPanel == _SubPanel.nudge,
          onTap: () => _toggleSubPanel(_SubPanel.nudge),
        ),
        _ToolbarItem(
          icon: Icons.delete_outline,
          label: 'Delete',
          onTap: controller.deleteSelected,
        ),
      ],
    );
  }

  // --------------------------------------------------------------------------
  // DOCKED SUB-PANEL BUILDER (Directly above bottom toolbar)
  // --------------------------------------------------------------------------
  Widget _buildSubPanel(CertificateElement? element) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: (widget.availableHeight * .42).clamp(100.0, 260.0),
      ),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        border: Border(
          top: BorderSide(
            color: Theme.of(
              context,
            ).colorScheme.outlineVariant.withValues(alpha: .6),
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Sub-panel header
          Row(
            children: [
              Expanded(
                child: Text(
                  _titleForSubPanel(_activeSubPanel),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
              IconButton(
                iconSize: 28,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.close),
                onPressed: _closeSubPanel,
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Sub-panel content
          Flexible(
            child: SingleChildScrollView(child: _buildSubPanelContent(element)),
          ),
        ],
      ),
    );
  }

  String _titleForSubPanel(_SubPanel panel) {
    return switch (panel) {
      _SubPanel.none => '',
      _SubPanel.crop => 'Crop image • sides or corners',
      _SubPanel.variables => 'Place a spreadsheet column',
      _SubPanel.zoom => 'Canvas zoom',
      _SubPanel.edit => 'Edit Text Template',
      _SubPanel.font => 'Font Family',
      _SubPanel.textStyles => 'Text Style Presets',
      _SubPanel.fontSize => 'Font Size',
      _SubPanel.color => 'Text Color',
      _SubPanel.format => 'Text Format & Alignment',
      _SubPanel.spacing => 'Letter Spacing & Line Height',
      _SubPanel.effects => 'Text Effects & Shadow',
      _SubPanel.transparency => 'Transparency (Opacity)',
      _SubPanel.flip => 'Image Flip',
      _SubPanel.fit => 'Image Box Fit',
      _SubPanel.imageEffects => 'Image Effect',
      _SubPanel.layers => 'Layer Order',
      _SubPanel.position => 'Canvas Alignment',
      _SubPanel.nudge => 'Nudge Position',
      _SubPanel.more => 'Element Options',
      _SubPanel.pageSwitcher => 'Switch Certificate Page',
    };
  }

  Widget _buildSubPanelContent(CertificateElement? element) {
    switch (_activeSubPanel) {
      case _SubPanel.crop:
        if (element == null) return const SizedBox.shrink();
        return Column(
          children: [
            ImageCropEditor(
              height: 150,
              background: BackgroundImageModel(
                id: element.id,
                name: element.template,
                path: element.assetPath,
                crop: element.crop,
                flipX: element.flipX,
                flipY: element.flipY,
              ),
              image:
                  element.assetPath == null
                      ? null
                      : controller.images[element.assetPath!],
              onGestureStart: controller.beginCanvasGesture,
              onGestureEnd: controller.endCanvasGesture,
              onChanged:
                  (crop) => controller.updateSelected(
                    (item) =>
                        item.copyWith(crop: crop.copyWith(aspectLabel: 'Free')),
                  ),
            ),
            TextButton.icon(
              onPressed: controller.applySelectedCropToAll,
              icon: const Icon(Icons.copy_all),
              label: const Text('Apply crop to all pages'),
            ),
          ],
        );
      case _SubPanel.variables:
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final header in controller.headers)
              ActionChip(
                avatar: const Icon(Icons.add, size: 24),
                label: Text(header),
                onPressed: () => controller.addText('{$header}'),
              ),
          ],
        );
      case _SubPanel.zoom:
        return Row(
          children: [
            IconButton(
              tooltip: 'Zoom out',
              icon: const Icon(Icons.remove),
              onPressed:
                  () => controller.setCanvasZoom(controller.zoom.value / 1.25),
            ),
            Expanded(
              child: Slider(
                value: controller.zoom.value.clamp(.25, 6),
                min: .25,
                max: 6,
                onChanged: controller.setCanvasZoom,
              ),
            ),
            IconButton(
              tooltip: 'Zoom in',
              icon: const Icon(Icons.add),
              onPressed:
                  () => controller.setCanvasZoom(controller.zoom.value * 1.25),
            ),
            TextButton(
              onPressed: controller.fitCanvas,
              child: const Text('Fit'),
            ),
          ],
        );

      case _SubPanel.edit:
        if (element == null) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _textController,
              maxLines: 2,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                isDense: true,
                hintText: 'Enter text or dynamic tokens...',
              ),
              onChanged: (val) {
                controller.updateSelected(
                  (item) => item.copyWith(template: val),
                );
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final token in [
                  ...controller.headers.map((h) => '{$h}'),
                  '{#}',
                  '{today}',
                  '{Name|upper}',
                  '{Name|title}',
                ])
                  ActionChip(
                    label: Text(token, style: const TextStyle(fontSize: 11)),
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      final selection = _textController.selection;
                      final start =
                          selection.isValid
                              ? selection.start
                              : _textController.text.length;
                      final end = selection.isValid ? selection.end : start;
                      final updated = _textController.text.replaceRange(
                        start,
                        end,
                        token,
                      );
                      _textController.value = TextEditingValue(
                        text: updated,
                        selection: TextSelection.collapsed(
                          offset: start + token.length,
                        ),
                      );
                      controller.updateSelected(
                        (item) => item.copyWith(template: updated),
                      );
                    },
                  ),
              ],
            ),
          ],
        );

      case _SubPanel.font:
        if (element == null) return const SizedBox.shrink();
        return Column(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final font in FontManager.bundledFonts)
                  ChoiceChip(
                    label: Text(font),
                    selected: element.fontFamily == font,
                    onSelected: (_) {
                      controller.updateSelected(
                        (item) => item.copyWith(fontFamily: font),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: controller.uploadFont,
              icon: const Icon(Icons.upload_file, size: 16),
              label: const Text('Upload Custom Font (.ttf / .otf)'),
            ),
          ],
        );

      case _SubPanel.textStyles:
        if (element == null) return const SizedBox.shrink();
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ActionChip(
              avatar: const Icon(Icons.format_size, size: 16),
              label: const Text('Heading (64px, Bold)'),
              onPressed:
                  () => controller.updateSelected(
                    (item) => item.copyWith(fontSize: 64, bold: true),
                  ),
            ),
            ActionChip(
              avatar: const Icon(Icons.text_fields, size: 16),
              label: const Text('Subheading (42px)'),
              onPressed:
                  () => controller.updateSelected(
                    (item) => item.copyWith(fontSize: 42, bold: false),
                  ),
            ),
            ActionChip(
              avatar: const Icon(Icons.short_text, size: 16),
              label: const Text('Body Text (28px)'),
              onPressed:
                  () => controller.updateSelected(
                    (item) => item.copyWith(fontSize: 28, bold: false),
                  ),
            ),
            ActionChip(
              avatar: const Icon(Icons.notes, size: 16),
              label: const Text('Caption (18px)'),
              onPressed:
                  () => controller.updateSelected(
                    (item) => item.copyWith(fontSize: 18, bold: false),
                  ),
            ),
          ],
        );

      case _SubPanel.fontSize:
        if (element == null) return const SizedBox.shrink();
        return Row(
          children: [
            IconButton(
              icon: const Icon(Icons.remove),
              onPressed:
                  () => controller.updateSelected(
                    (item) => item.copyWith(
                      fontSize: (item.fontSize - 2).clamp(8, 140),
                    ),
                  ),
            ),
            Expanded(
              child: Slider(
                value: element.fontSize.clamp(8, 140),
                min: 8,
                max: 140,
                divisions: 132,
                label: element.fontSize.round().toString(),
                onChanged: (val) {
                  controller.updateSelected(
                    (item) => item.copyWith(fontSize: val),
                  );
                },
              ),
            ),
            SizedBox(
              width: 44,
              child: Text(
                '${element.fontSize.round()}px',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add),
              onPressed:
                  () => controller.updateSelected(
                    (item) => item.copyWith(
                      fontSize: (item.fontSize + 2).clamp(8, 140),
                    ),
                  ),
            ),
          ],
        );

      case _SubPanel.color:
        if (element == null) return const SizedBox.shrink();
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final colorVal in AppConstants.swatches)
              InkWell(
                onTap: () {
                  controller.updateSelected(
                    (item) => item.copyWith(color: Color(colorVal)),
                  );
                },
                borderRadius: BorderRadius.circular(999),
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: Color(colorVal),
                  child:
                      element.color.toARGB32() == colorVal
                          ? const Icon(
                            Icons.check,
                            size: 18,
                            color: Colors.white,
                          )
                          : null,
                ),
              ),
          ],
        );

      case _SubPanel.format:
        if (element == null) return const SizedBox.shrink();
        return Column(
          children: [
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: const Text(
                    'B',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  selected: element.bold,
                  onSelected:
                      (_) => controller.updateSelected(
                        (item) => item.copyWith(bold: !item.bold),
                      ),
                ),
                FilterChip(
                  label: const Text(
                    'I',
                    style: TextStyle(fontStyle: FontStyle.italic),
                  ),
                  selected: element.italic,
                  onSelected:
                      (_) => controller.updateSelected(
                        (item) => item.copyWith(italic: !item.italic),
                      ),
                ),
                FilterChip(
                  label: const Text(
                    'U',
                    style: TextStyle(decoration: TextDecoration.underline),
                  ),
                  selected: element.underline,
                  onSelected:
                      (_) => controller.updateSelected(
                        (item) => item.copyWith(underline: !item.underline),
                      ),
                ),
                FilterChip(
                  label: const Text(
                    'S',
                    style: TextStyle(decoration: TextDecoration.lineThrough),
                  ),
                  selected: element.strike,
                  onSelected:
                      (_) => controller.updateSelected(
                        (item) => item.copyWith(strike: !item.strike),
                      ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SegmentedButton<TextAlign>(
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
              onSelectionChanged: (val) {
                controller.updateSelected(
                  (item) => item.copyWith(horizontalAlign: val.first),
                );
              },
            ),
          ],
        );

      case _SubPanel.spacing:
        if (element == null) return const SizedBox.shrink();
        return Column(
          children: [
            Row(
              children: [
                const SizedBox(width: 100, child: Text('Letter spacing')),
                Expanded(
                  child: Slider(
                    value: element.letterSpacing.clamp(-2, 12),
                    min: -2,
                    max: 12,
                    onChanged: (val) {
                      controller.updateSelected(
                        (item) => item.copyWith(letterSpacing: val),
                      );
                    },
                  ),
                ),
                Text(element.letterSpacing.toStringAsFixed(1)),
              ],
            ),
            Row(
              children: [
                const SizedBox(width: 100, child: Text('Line height')),
                Expanded(
                  child: Slider(
                    value: element.lineHeight.clamp(0.8, 2.5),
                    min: 0.8,
                    max: 2.5,
                    onChanged: (val) {
                      controller.updateSelected(
                        (item) => item.copyWith(lineHeight: val),
                      );
                    },
                  ),
                ),
                Text(element.lineHeight.toStringAsFixed(2)),
              ],
            ),
          ],
        );

      case _SubPanel.effects:
        if (element == null) return const SizedBox.shrink();
        return Row(
          children: [
            const SizedBox(width: 90, child: Text('Shadow Blur')),
            Expanded(
              child: Slider(
                value: element.shadowBlur.clamp(0, 30),
                min: 0,
                max: 30,
                onChanged: (val) {
                  controller.updateSelected(
                    (item) => item.copyWith(
                      shadowBlur: val,
                      shadowColor:
                          val > 0 ? Colors.black45 : Colors.transparent,
                    ),
                  );
                },
              ),
            ),
            Text('${element.shadowBlur.round()}'),
          ],
        );

      case _SubPanel.transparency:
        if (element == null) return const SizedBox.shrink();
        return Row(
          children: [
            const SizedBox(width: 90, child: Text('Opacity')),
            Expanded(
              child: Slider(
                value: element.opacity.clamp(0.05, 1.0),
                min: 0.05,
                max: 1.0,
                onChanged: (val) {
                  controller.updateSelected(
                    (item) => item.copyWith(opacity: val),
                  );
                },
              ),
            ),
            Text('${(element.opacity * 100).round()}%'),
          ],
        );

      case _SubPanel.flip:
        if (element == null) return const SizedBox.shrink();
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              avatar: const Icon(Icons.flip, size: 16),
              label: const Text('Flip Horizontal'),
              selected: element.flipX,
              onSelected:
                  (_) => controller.updateSelected(
                    (item) => item.copyWith(flipX: !item.flipX),
                  ),
            ),
            const SizedBox(width: 12),
            FilterChip(
              avatar: const Icon(Icons.flip_camera_android, size: 16),
              label: const Text('Flip Vertical'),
              selected: element.flipY,
              onSelected:
                  (_) => controller.updateSelected(
                    (item) => item.copyWith(flipY: !item.flipY),
                  ),
            ),
          ],
        );

      case _SubPanel.fit:
        if (element == null) return const SizedBox.shrink();
        return SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 'contain', label: Text('Contain')),
            ButtonSegment(value: 'cover', label: Text('Cover')),
            ButtonSegment(value: 'fill', label: Text('Fill')),
          ],
          selected: {element.boxFit},
          onSelectionChanged: (val) {
            controller.updateSelected(
              (item) => item.copyWith(boxFit: val.first),
            );
          },
        );

      case _SubPanel.imageEffects:
        return const Center(
          child: Text('To apply full background filters, use the Images tab.'),
        );

      case _SubPanel.layers:
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: controller.bringForward,
              icon: const Icon(Icons.arrow_upward, size: 16),
              label: const Text('Bring Forward'),
            ),
            OutlinedButton.icon(
              onPressed: controller.sendBackward,
              icon: const Icon(Icons.arrow_downward, size: 16),
              label: const Text('Send Backward'),
            ),
            OutlinedButton.icon(
              onPressed: controller.bringToFront,
              icon: const Icon(Icons.vertical_align_top, size: 16),
              label: const Text('Bring to Front'),
            ),
            OutlinedButton.icon(
              onPressed: controller.sendToBack,
              icon: const Icon(Icons.vertical_align_bottom, size: 16),
              label: const Text('Send to Back'),
            ),
          ],
        );

      case _SubPanel.position:
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              label: const Text('Top'),
              onPressed: () => controller.alignSelected(top: true),
            ),
            ActionChip(
              label: const Text('Middle'),
              onPressed: () => controller.alignSelected(middleV: true),
            ),
            ActionChip(
              label: const Text('Bottom'),
              onPressed: () => controller.alignSelected(bottom: true),
            ),
            ActionChip(
              label: const Text('Left'),
              onPressed: () => controller.alignSelected(left: true),
            ),
            ActionChip(
              label: const Text('Center'),
              onPressed: () => controller.alignSelected(centerH: true),
            ),
            ActionChip(
              label: const Text('Right'),
              onPressed: () => controller.alignSelected(right: true),
            ),
          ],
        );

      case _SubPanel.nudge:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              onPressed: () => controller.nudgeSelected(-0.01, 0),
              icon: const Icon(Icons.arrow_back),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              onPressed: () => controller.nudgeSelected(0.01, 0),
              icon: const Icon(Icons.arrow_forward),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              onPressed: () => controller.nudgeSelected(0, -0.01),
              icon: const Icon(Icons.arrow_upward),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              onPressed: () => controller.nudgeSelected(0, 0.01),
              icon: const Icon(Icons.arrow_downward),
            ),
          ],
        );

      case _SubPanel.more:
        if (element == null) return const SizedBox.shrink();
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: controller.duplicateSelected,
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('Duplicate'),
            ),
            OutlinedButton.icon(
              onPressed:
                  () => controller.updateSelected(
                    (item) => item.copyWith(locked: !item.locked),
                  ),
              icon: Icon(
                element.locked ? Icons.lock : Icons.lock_open,
                size: 16,
              ),
              label: Text(element.locked ? 'Unlock' : 'Lock'),
            ),
            OutlinedButton.icon(
              onPressed: controller.promoteSelectedToMaster,
              icon: const Icon(Icons.public, size: 16),
              label: const Text('Apply to All Pages'),
            ),
            OutlinedButton.icon(
              onPressed: controller.deleteSelected,
              icon: const Icon(
                Icons.delete_outline,
                color: Colors.red,
                size: 16,
              ),
              label: const Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        );

      case _SubPanel.pageSwitcher:
        final count = controller.activeRows.length;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PageScopeBar(showNavigation: false),
            SizedBox(
              height: 60,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: count,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final selected = controller.selectedPage.value == idx;
                  return ChoiceChip(
                    selected: selected,
                    label: Text('Page ${idx + 1}'),
                    onSelected: (_) {
                      controller.selectPage(idx);
                      _closeSubPanel();
                    },
                  );
                },
              ),
            ),
          ],
        );

      case _SubPanel.none:
        return const SizedBox.shrink();
    }
  }
}

class _ToolbarItem extends StatelessWidget {
  const _ToolbarItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.large = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color =
        selected ? theme.colorScheme.primary : theme.colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: BoxConstraints(minWidth: large ? 84 : 80, minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          decoration: BoxDecoration(
            color:
                selected
                    ? theme.colorScheme.primaryContainer.withValues(alpha: .5)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: large ? 40 : 32, color: color),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
