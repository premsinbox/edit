import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import '../../core/utils/font_catalog.dart';
import '../../core/utils/feedback.dart';
import '../../core/utils/variables.dart';
import '../../core/widgets/app_icon.dart';
import 'editor_controller.dart';

class FontPicker extends StatefulWidget {
  const FontPicker({super.key, required this.controller});
  final EditorController controller;
  @override
  State<FontPicker> createState() => _FontPickerState();
}

class _FontPickerState extends State<FontPicker> {
  String query = '', category = 'All';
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
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 12,
        ),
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
                    onPressed: () async {
                      try {
                        final file = await FilePicker.platform.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: ['ttf', 'otf'],
                        );
                        if (file?.files.single.path == null) {
                          return;
                        }
                        final source = file!.files.single.path!;
                        final destination = p.join(
                          (await FontCatalog.fontDirectory()).path,
                          p.basename(source),
                        );
                        await File(source).copy(destination);
                        await FontCatalog.register(destination);
                        setState(() {});
                      } catch (e) {
                        notice('Could not load font: $e');
                      }
                    },
                    icon: const AppIcon('add'),
                  ),
                  IconButton(
                    onPressed: () => Get.back(),
                    icon: const AppIcon('check'),
                  ),
                ],
              ),
              Obx(() {
                final l = c.selectedLayer.value!;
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
                        child: ChoiceChip(
                          label: Text(cat),
                          selected: category == cat,
                          onSelected: (_) => setState(() => category = cat),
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
                    trailing:
                        c.selectedLayer.value?.font == name
                            ? const AppIcon('check')
                            : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
