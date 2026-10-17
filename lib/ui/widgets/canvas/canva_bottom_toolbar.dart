import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../bloc/project/project_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/fonts/font_manager.dart';
import '../../../data/models/certificate_element.dart';
import '../../editor/signature_screen.dart';

enum _SubPanel {
  none,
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

class CanvaBottomToolbar extends StatefulWidget {
  const CanvaBottomToolbar({super.key});

  @override
  State<CanvaBottomToolbar> createState() => _CanvaBottomToolbarState();
}

class _CanvaBottomToolbarState extends State<CanvaBottomToolbar> {
  _SubPanel _activeSubPanel = _SubPanel.none;
  String? _lastSelectedId;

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

      // Auto close or reset sub-panel when selection changes
      if (controller.selectedElementId.value != _lastSelectedId) {
        _lastSelectedId = controller.selectedElementId.value;
        _activeSubPanel = _SubPanel.none;
      }

      return Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .12),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. Docked Sub-Panel (Slides up when a tool is tapped)
              if (_activeSubPanel != _SubPanel.none)
                _buildSubPanel(element),

              // 2. Main Horizontal Scrollable Bottom Toolbar
              Container(
                height: 64,
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .5),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    // Horizontally scrolling tools list
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        child: element == null
                            ? _buildInitialDataToolbar()
                            : _buildElementToolbar(element),
                      ),
                    ),

                    // Far-Right Checkmark Button (✓) to confirm & deselect
                    if (element != null || _activeSubPanel != _SubPanel.none)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: InkWell(
                          onTap: () {
                            _closeSubPanel();
                            controller.selectElement(null);
                          },
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Theme.of(context).colorScheme.primaryContainer,
                              border: Border.all(
                                color: Theme.of(context).colorScheme.primary,
                                width: 1.5,
                              ),
                            ),
                            child: Icon(
                              Icons.check,
                              color: Theme.of(context).colorScheme.onPrimaryContainer,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  // --------------------------------------------------------------------------
  // INITIAL STATE (No element selected): Show Extracted Data Column Chips & Quick Adders
  // --------------------------------------------------------------------------
  Widget _buildInitialDataToolbar() {
    final headers = controller.headers;
    return Row(
      children: [
        // Extracted data chips
        if (headers.isNotEmpty) ...[
          const Icon(Icons.dataset_outlined, size: 18, color: Colors.grey),
          const SizedBox(width: 6),
          for (final header in headers)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                avatar: const Icon(Icons.add, size: 16),
                label: Text(
                  '{$header}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                onPressed: () {
                  controller.addText('{$header}');
                  Get.snackbar(
                    'Field Added',
                    'Placed {$header} on certificate',
                    snackPosition: SnackPosition.BOTTOM,
                    duration: const Duration(seconds: 1),
                  );
                },
              ),
            ),
          const VerticalDivider(width: 16, indent: 10, endIndent: 10),
        ],

        // Quick add element tools
        _ToolbarItem(
          icon: Icons.title,
          label: 'Text',
          onTap: () => controller.addText(),
        ),
        _ToolbarItem(
          icon: Icons.image_outlined,
          label: 'Image',
          onTap: controller.addImageElement,
        ),
        _ToolbarItem(
          icon: Icons.draw_outlined,
          label: 'Signature',
          onTap: () => Get.to(() => const SignatureScreen()),
        ),
        _ToolbarItem(
          icon: Icons.qr_code_2,
          label: 'QR Code',
          onTap: controller.addQr,
        ),
        const VerticalDivider(width: 16, indent: 10, endIndent: 10),

        // Scope toggle
        _ToolbarItem(
          icon: controller.scope.value == EditScope.allPages
              ? Icons.public
              : Icons.looks_one,
          label: controller.scope.value == EditScope.allPages ? 'All Pages' : 'This Page',
          selected: controller.scope.value == EditScope.thisPageOnly,
          onTap: () {
            controller.scope.value =
                controller.scope.value == EditScope.allPages
                    ? EditScope.thisPageOnly
                    : EditScope.allPages;
          },
        ),

        // Page selector button
        _ToolbarItem(
          icon: Icons.pages_outlined,
          label: 'Page ${controller.selectedPage.value + 1}/${controller.activeRows.length}',
          selected: _activeSubPanel == _SubPanel.pageSwitcher,
          onTap: () => _toggleSubPanel(_SubPanel.pageSwitcher),
        ),

        // Zoom fit
        _ToolbarItem(
          icon: Icons.fit_screen,
          label: 'Fit Screen',
          onTap: () => controller.zoom.value = 0.72,
        ),
      ],
    );
  }

  // --------------------------------------------------------------------------
  // ELEMENT TOOLBAR (When an element is selected)
  // --------------------------------------------------------------------------
  Widget _buildElementToolbar(CertificateElement element) {
    if (element.type == CertificateElementType.text) {
      return _buildTextToolbar(element);
    } else if (element.type == CertificateElementType.image) {
      return _buildImageToolbar(element);
    } else if (element.type == CertificateElementType.qr) {
      return _buildQrToolbar(element);
    } else {
      return _buildSignatureToolbar(element);
    }
  }

  Widget _buildTextToolbar(CertificateElement element) {
    return Row(
      children: [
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
          icon: Icons.color_lens_outlined,
          label: 'Effects',
          selected: _activeSubPanel == _SubPanel.imageEffects,
          onTap: () => _toggleSubPanel(_SubPanel.imageEffects),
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
      constraints: const BoxConstraints(maxHeight: 220),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        border: Border(
          top: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .6),
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Sub-panel header
          Row(
            children: [
              Text(
                _titleForSubPanel(_activeSubPanel),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const Spacer(),
              IconButton(
                iconSize: 18,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                icon: const Icon(Icons.close),
                onPressed: _closeSubPanel,
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Sub-panel content
          Flexible(
            child: SingleChildScrollView(
              child: _buildSubPanelContent(element),
            ),
          ),
        ],
      ),
    );
  }

  String _titleForSubPanel(_SubPanel panel) {
    return switch (panel) {
      _SubPanel.none => '',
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
      case _SubPanel.edit:
        if (element == null) return const SizedBox.shrink();
        final textCtrl = TextEditingController(text: element.template);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: textCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                isDense: true,
                hintText: 'Enter text or dynamic tokens...',
              ),
              onChanged: (val) {
                controller.updateSelected((item) => item.copyWith(template: val));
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
                      final updated = '${element.template}$token';
                      controller.updateSelected((item) => item.copyWith(template: updated));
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
                      controller.updateSelected((item) => item.copyWith(fontFamily: font));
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
              onPressed: () => controller.updateSelected(
                (item) => item.copyWith(fontSize: 64, bold: true),
              ),
            ),
            ActionChip(
              avatar: const Icon(Icons.text_fields, size: 16),
              label: const Text('Subheading (42px)'),
              onPressed: () => controller.updateSelected(
                (item) => item.copyWith(fontSize: 42, bold: false),
              ),
            ),
            ActionChip(
              avatar: const Icon(Icons.short_text, size: 16),
              label: const Text('Body Text (28px)'),
              onPressed: () => controller.updateSelected(
                (item) => item.copyWith(fontSize: 28, bold: false),
              ),
            ),
            ActionChip(
              avatar: const Icon(Icons.notes, size: 16),
              label: const Text('Caption (18px)'),
              onPressed: () => controller.updateSelected(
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
              onPressed: () => controller.updateSelected(
                (item) => item.copyWith(fontSize: (item.fontSize - 2).clamp(8, 140)),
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
                  controller.updateSelected((item) => item.copyWith(fontSize: val));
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
              onPressed: () => controller.updateSelected(
                (item) => item.copyWith(fontSize: (item.fontSize + 2).clamp(8, 140)),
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
                  child: element.color.toARGB32() == colorVal
                      ? const Icon(Icons.check, size: 18, color: Colors.white)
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
                  label: const Text('B', style: TextStyle(fontWeight: FontWeight.bold)),
                  selected: element.bold,
                  onSelected: (_) => controller.updateSelected(
                    (item) => item.copyWith(bold: !item.bold),
                  ),
                ),
                FilterChip(
                  label: const Text('I', style: TextStyle(fontStyle: FontStyle.italic)),
                  selected: element.italic,
                  onSelected: (_) => controller.updateSelected(
                    (item) => item.copyWith(italic: !item.italic),
                  ),
                ),
                FilterChip(
                  label: const Text('U', style: TextStyle(decoration: TextDecoration.underline)),
                  selected: element.underline,
                  onSelected: (_) => controller.updateSelected(
                    (item) => item.copyWith(underline: !item.underline),
                  ),
                ),
                FilterChip(
                  label: const Text('S', style: TextStyle(decoration: TextDecoration.lineThrough)),
                  selected: element.strike,
                  onSelected: (_) => controller.updateSelected(
                    (item) => item.copyWith(strike: !item.strike),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SegmentedButton<TextAlign>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: TextAlign.left, icon: Icon(Icons.format_align_left)),
                ButtonSegment(value: TextAlign.center, icon: Icon(Icons.format_align_center)),
                ButtonSegment(value: TextAlign.right, icon: Icon(Icons.format_align_right)),
                ButtonSegment(value: TextAlign.justify, icon: Icon(Icons.format_align_justify)),
              ],
              selected: {element.horizontalAlign},
              onSelectionChanged: (val) {
                controller.updateSelected((item) => item.copyWith(horizontalAlign: val.first));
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
                      controller.updateSelected((item) => item.copyWith(letterSpacing: val));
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
                      controller.updateSelected((item) => item.copyWith(lineHeight: val));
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
                      shadowColor: val > 0 ? Colors.black45 : Colors.transparent,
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
                  controller.updateSelected((item) => item.copyWith(opacity: val));
                },
              ),
            ),
            Text('${(element.opacity * 100).round()}%'),
          ],
        );

      case _SubPanel.flip:
        if (element == null) return const SizedBox.shrink();
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FilterChip(
              avatar: const Icon(Icons.flip, size: 16),
              label: const Text('Flip Horizontal'),
              selected: element.flipX,
              onSelected: (_) => controller.updateSelected(
                (item) => item.copyWith(flipX: !item.flipX),
              ),
            ),
            const SizedBox(width: 12),
            FilterChip(
              avatar: const Icon(Icons.flip_camera_android, size: 16),
              label: const Text('Flip Vertical'),
              selected: element.flipY,
              onSelected: (_) => controller.updateSelected(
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
            controller.updateSelected((item) => item.copyWith(boxFit: val.first));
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
              onPressed: () => controller.updateSelected(
                (item) => item.copyWith(locked: !item.locked),
              ),
              icon: Icon(element.locked ? Icons.lock : Icons.lock_open, size: 16),
              label: Text(element.locked ? 'Unlock' : 'Lock'),
            ),
            OutlinedButton.icon(
              onPressed: controller.promoteSelectedToMaster,
              icon: const Icon(Icons.public, size: 16),
              label: const Text('Apply to All Pages'),
            ),
            OutlinedButton.icon(
              onPressed: controller.deleteSelected,
              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 16),
              label: const Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        );

      case _SubPanel.pageSwitcher:
        final count = controller.activeRows.length;
        return SizedBox(
          height: 100,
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
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected ? theme.colorScheme.primary : theme.colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? theme.colorScheme.primaryContainer.withValues(alpha: .5) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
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
