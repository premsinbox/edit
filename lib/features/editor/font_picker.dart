import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:file_picker/file_picker.dart';
import '../../core/utils/font_catalog.dart';
import '../../core/utils/feedback.dart';
import '../../core/utils/variables.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/option_pill.dart';
import 'editor_controller.dart';

class FontPicker extends StatefulWidget {
  const FontPicker({super.key, required this.controller});
  final EditorController controller;
  @override
  State<FontPicker> createState() => _FontPickerState();
}

class _FontPickerState extends State<FontPicker> {
  String query = '', category = 'All';
  bool importing = false;
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final names =
        [...FontCatalog.bundled, ...FontCatalog.imported.keys]
            .where(
              (n) =>
                  n.toLowerCase().contains(query.toLowerCase()) &&
                  (category == 'All' || FontCatalog.category(n) == category),
            )
            .toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .76,
          child: ListView(
            children: [
              Row(
                children: [
                  Text(
                    'Choose a font',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Import free or licensed font',
                    onPressed:
                        importing
                            ? null
                            : () async {
                              setState(() => importing = true);
                              try {
                                final file = await FilePicker.platform
                                    .pickFiles(
                                      type: FileType.custom,
                                      allowedExtensions: ['ttf', 'otf'],
                                    );
                                if (!mounted ||
                                    file?.files.single.path == null) {
                                  return;
                                }
                                await FontCatalog.importFont(
                                  file!.files.single.path!,
                                );
                                if (mounted) setState(() {});
                              } catch (e) {
                                notice('Could not load font: $e');
                              } finally {
                                if (mounted) setState(() => importing = false);
                              }
                            },
                    icon: const AppIcon('add'),
                  ),
                  IconButton(
                    onPressed: () => Get.back(),
                    tooltip: 'Close fonts',
                    icon: const AppIcon('close'),
                  ),
                ],
              ),
              Obx(() {
                final l = c.selectedLayer.value;
                if (l == null) return const SizedBox.shrink();
                return ListTile(
                  title: Text(
                    Variables.resolve(
                      l.text,
                      c.flow.recipient?.cells ?? {},
                      c.flow.page.value,
                      c.flow.p.name,
                    ),
                    maxLines: 2,
                    style: TextStyle(fontFamily: l.font, fontSize: 24),
                  ),
                  trailing: AppIcon(l.locked ? 'lock' : 'unlock'),
                );
              }),
              TextField(
                onChanged: (v) => setState(() => query = v),
                decoration: const InputDecoration(
                  hintText: 'Search fonts',
                  prefixIcon: Padding(
                    padding: EdgeInsets.all(12),
                    child: AppIcon('search'),
                  ),
                ),
              ),
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final cat in [
                      'All',
                      'Sans',
                      'Serif',
                      'Display',
                      'Handwriting',
                      'Tamil',
                      'Hindi',
                      'Telugu',
                      'Others',
                      'My fonts',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: OptionPill(
                          label: cat,
                          selected: category == cat,
                          onTap: () => setState(() => category = cat),
                          compact: true,
                        ),
                      ),
                  ],
                ),
              ),
              for (final name in names)
                Obx(
                  () => ListTile(
                    onTap: () => c.edit((l) => l.font = name),
                    title: Text(
                      name,
                      style: TextStyle(fontFamily: name, fontSize: 22),
                    ),
                    subtitle: Text(FontCatalog.category(name)),
                    selected: c.selectedLayer.value?.font == name,
                    selectedTileColor:
                        Theme.of(context).colorScheme.primaryContainer,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

void openFontSheet(EditorController c) {
  Get.bottomSheet(
    FontPicker(controller: c),
    isScrollControlled: true,
    persistent: false,
    backgroundColor: Get.theme.colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
  );
}
