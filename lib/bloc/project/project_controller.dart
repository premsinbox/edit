import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;

import '../../core/constants/app_constants.dart';
import '../../core/fonts/font_manager.dart';
import '../../core/utils/debouncer.dart';
import '../../data/models/background_image_model.dart';
import '../../data/models/certificate_element.dart';
import '../../data/models/certificate_project.dart';
import '../../data/models/certificate_row.dart';
import '../../data/models/health_check_result.dart';
import '../../data/models/imported_sheet.dart';
import '../../data/parsers/tabular_parser.dart';
import '../../data/repositories/project_repository.dart';
import '../../render/certificate_painter.dart';

enum ProjectStep { images, data, design, export }

enum EditScope { allPages, thisPageOnly }

enum ContextPanel { insert, text, image, qr, signature, layers }

class ProjectController extends GetxController with WidgetsBindingObserver {
  ProjectController({
    required this.repository,
    required CertificateProject initialProject,
    ProjectStep? initialStep,
  }) : project = initialProject.obs,
       step = (initialStep ??
               (initialProject.backgrounds.isEmpty
                   ? ProjectStep.images
                   : ProjectStep.design))
           .obs;

  final ProjectRepository repository;
  final Rx<CertificateProject> project;
  final Rx<ProjectStep> step;
  final selectedPage = 0.obs;
  final selectedElementId = RxnString();
  final scope = EditScope.allPages.obs;
  final contextPanel = ContextPanel.insert.obs;
  final zoom = 1.0.obs;
  final snapGuide = Rxn<SnapGuide>();
  final images = <String, ui.Image>{}.obs;
  final workbook = Rxn<ImportedWorkbook>();
  final selectedSheetIndex = 0.obs;
  final headerRow = 0.obs;
  final autosaving = false.obs;
  final ignoredIssues = <String>{}.obs;

  final _debouncer = Debouncer(AppConstants.autosaveDelay);
  final _history = <String>[];
  final _future = <String>[];

  CertificateProject get value => project.value;
  List<CertificateRow> get activeRows => value.activeRows;
  List<String> get headers {
    final row = value.rows.firstOrNull;
    if (row == null) {
      return const [];
    }
    return row.values.keys.toList(growable: false);
  }

  bool get hasBackgrounds => value.backgrounds.isNotEmpty;
  bool get hasData => value.rows.isNotEmpty;
  bool get canDesign => hasBackgrounds && hasData;

  void updateProjectName(String newName) {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    _mutate((current) => current.copyWith(name: trimmed), record: true);
  }

  CertificateElement? get selectedElement {
    final id = selectedElementId.value;
    if (id == null) {
      return null;
    }
    return elementsForSelectedPage().firstWhereOrNull((item) => item.id == id);
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    reloadImages();
    _pushHistory();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _debouncer.dispose();
    unawaited(flushAutosave(snapshotLabel: 'Closed project'));
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(flushAutosave(snapshotLabel: 'App paused'));
    }
  }

  Future<void> reloadImages() async {
    final paths = <String>{
      for (final background in value.backgrounds)
        if (background.path != null) background.path!,
      for (final element in value.masterElements)
        if (element.assetPath != null) element.assetPath!,
      for (final override in value.pageOverrides.values)
        for (final element in override.values)
          if (element.assetPath != null) element.assetPath!,
    };
    final tasks = <Future<void>>[];
    for (final path in paths) {
      if (images.containsKey(path)) {
        continue;
      }
      final file = File(path);
      tasks.add(() async {
        if (!await file.exists()) {
          return;
        }
        try {
          final decoded = await _decodeImage(await file.readAsBytes());
          images[path] = decoded;
        } catch (_) {
          // A broken asset should not block the whole editor.
        }
      }());
    }
    if (tasks.isNotEmpty) {
      await Future.wait(tasks);
      images.refresh();
    }
  }

  Future<ui.Image> _decodeImage(Uint8List bytes) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromList(bytes, completer.complete);
    return completer.future;
  }

  Future<void> flushAutosave({String? snapshotLabel}) async {
    autosaving.value = true;
    try {
      await repository.saveProject(value);
      if (snapshotLabel != null) {
        await repository.snapshot(value, snapshotLabel);
      }
    } finally {
      autosaving.value = false;
    }
  }

  void _scheduleSave() {
    _debouncer(() => flushAutosave());
  }

  void setStep(ProjectStep next) {
    step.value = next;
  }

  void selectPage(int index) {
    if (activeRows.isEmpty) {
      selectedPage.value = 0;
      return;
    }
    selectedPage.value = index.clamp(0, activeRows.length - 1).toInt();
    scope.value =
        selectedPage.value == 0 ? EditScope.allPages : EditScope.thisPageOnly;
    selectedElementId.value = null;
    contextPanel.value = ContextPanel.insert;
  }

  void selectElement(String? id) {
    selectedElementId.value = id;
    final element = selectedElement;
    contextPanel.value = switch (element?.type) {
      CertificateElementType.text => ContextPanel.text,
      CertificateElementType.image => ContextPanel.image,
      CertificateElementType.qr => ContextPanel.qr,
      CertificateElementType.signature => ContextPanel.signature,
      null => ContextPanel.insert,
    };
  }

  List<CertificateElement> elementsForSelectedPage() {
    return CertificatePainter.elementsForPage(value, selectedPage.value);
  }

  void addText([String template = 'Text']) {
    _mutate((current) {
      final element = CertificateElement(
        id: 'text_${DateTime.now().microsecondsSinceEpoch}',
        type: CertificateElementType.text,
        template: template,
        rect: const Rect.fromLTWH(.32, .42, .36, .11),
        fontSize: template.startsWith('{') ? 48 : 40,
      );
      selectedElementId.value = element.id;
      contextPanel.value = ContextPanel.text;
      if (scope.value == EditScope.thisPageOnly) {
        return _withPageOverride(current, selectedPage.value, element);
      }
      return current.copyWith(
        masterElements: [...current.masterElements, element],
      );
    }, record: true);
  }

  void addQr() {
    _mutate((current) {
      final element = CertificateElement(
        id: 'qr_${DateTime.now().microsecondsSinceEpoch}',
        type: CertificateElementType.qr,
        template: 'https://site/verify/{CertID}',
        rect: const Rect.fromLTWH(.78, .72, .12, .16),
      );
      selectedElementId.value = element.id;
      contextPanel.value = ContextPanel.qr;
      return current.copyWith(
        masterElements: [...current.masterElements, element],
      );
    }, record: true);
  }

  Future<void> addImageElement() async {
    final picked = await FilePicker.pickFile(type: FileType.image);
    if (picked?.path == null) {
      return;
    }
    final copied = await repository.copyAsset(value.id, File(picked!.path!));
    await reloadImages();
    _mutate((current) {
      final element = CertificateElement(
        id: 'image_${DateTime.now().microsecondsSinceEpoch}',
        type: CertificateElementType.image,
        template: picked.name,
        assetPath: copied.path,
        rect: const Rect.fromLTWH(.38, .68, .24, .16),
      );
      selectedElementId.value = element.id;
      contextPanel.value = ContextPanel.image;
      return current.copyWith(
        masterElements: [...current.masterElements, element],
      );
    }, record: true);
    await reloadImages();
  }

  Future<void> addSignatureFromBytes(Uint8List bytes) async {
    final dir = await repository.projectDir(value.id);
    final file = File(
      p.join(
        dir.path,
        'assets',
        'signature_${DateTime.now().microsecondsSinceEpoch}.png',
      ),
    );
    await file.writeAsBytes(bytes, flush: true);
    _mutate((current) {
      final element = CertificateElement(
        id: 'signature_${DateTime.now().microsecondsSinceEpoch}',
        type: CertificateElementType.signature,
        template: 'Signature',
        assetPath: file.path,
        rect: const Rect.fromLTWH(.58, .77, .22, .09),
      );
      selectedElementId.value = element.id;
      contextPanel.value = ContextPanel.signature;
      return current.copyWith(
        masterElements: [...current.masterElements, element],
      );
    }, record: true);
    await reloadImages();
  }

  Future<void> uploadBackgrounds() async {
    final picked = await FilePicker.pickFiles(type: FileType.image);
    if (picked.isEmpty) {
      return;
    }
    final additions = <BackgroundImageModel>[];
    for (final file in picked) {
      if (file.path == null) {
        continue;
      }
      final copied = await repository.copyAsset(value.id, File(file.path!));
      try {
        final bytes = await copied.readAsBytes();
        final decoded = await _decodeImage(bytes);
        images[copied.path] = decoded;
      } catch (_) {}
      additions.add(
        BackgroundImageModel(
          id: 'bg_${DateTime.now().microsecondsSinceEpoch}_${additions.length}',
          name: file.name,
          path: copied.path,
        ),
      );
    }
    images.refresh();
    _mutate((current) {
      return current.copyWith(
        backgrounds: [...current.backgrounds, ...additions],
      );
    }, record: true);
    await reloadImages();
  }

  void toggleBackground(String id, bool selected) {
    _mutate((current) {
      return current.copyWith(
        backgrounds: [
          for (final background in current.backgrounds)
            background.id == id
                ? background.copyWith(selected: selected)
                : background,
        ],
      );
    }, record: true);
  }

  void deleteBackground(String id) {
    _mutate((current) {
      return current.copyWith(
        backgrounds: current.backgrounds.where((item) => item.id != id).toList(),
      );
    }, record: true);
  }

  void updateBackground(
    BackgroundImageModel updated, {
    bool applyToSelected = false,
  }) {
    _mutate((current) {
      return current.copyWith(
        backgrounds: [
          for (final background in current.backgrounds)
            if (background.id == updated.id ||
                (applyToSelected && background.selected))
              background.copyWith(
                crop: updated.crop,
                flipX: updated.flipX,
                flipY: updated.flipY,
                effect: updated.effect,
              )
            else
              background,
        ],
      );
    }, record: true);
  }

  void setPairingMode(BackgroundPairingMode mode) {
    _mutate((current) => current.copyWith(pairingMode: mode), record: true);
  }

  void setPairingColumn(String column) {
    _mutate((current) => current.copyWith(pairingColumn: column), record: true);
  }

  Future<void> importDataFile() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['xlsx', 'csv', 'tsv'],
    );
    if (picked?.path == null) {
      return;
    }
    final parsed = await TabularParser.parseBytes(
      bytes: await File(picked!.path!).readAsBytes(),
      fileName: picked.name,
    );
    workbook.value = parsed;
    selectedSheetIndex.value = 0;
    headerRow.value = 0;
  }

  void commitWorkbook() {
    final book = workbook.value;
    if (book == null || book.sheets.isEmpty) {
      return;
    }
    final sheet = book.sheets[selectedSheetIndex.value];
    final headers = sheet.headersAt(headerRow.value);
    final rows = <CertificateRow>[];
    for (final row in sheet.rows.skip(headerRow.value + 1)) {
      final values = <String, String>{};
      for (var i = 0; i < headers.length; i++) {
        final header = headers[i].isEmpty ? 'Column ${i + 1}' : headers[i];
        values[header] = i < row.length ? row[i] : '';
      }
      if (values.values.any((item) => item.trim().isNotEmpty)) {
        rows.add(CertificateRow(values: values));
      }
    }
    _mutate((current) => current.copyWith(rows: rows), record: true);
    selectedPage.value = 0;
  }

  void updateCell(int rowIndex, String column, String value) {
    _mutate((current) {
      final rows = [...current.rows];
      final values = {...rows[rowIndex].values, column: value};
      rows[rowIndex] = rows[rowIndex].copyWith(values: values, edited: true);
      return current.copyWith(rows: rows);
    }, record: true);
  }

  void toggleSkipRow(int rowIndex, bool skipped) {
    _mutate((current) {
      final rows = [...current.rows];
      rows[rowIndex] = rows[rowIndex].copyWith(skipped: skipped);
      return current.copyWith(rows: rows);
    }, record: true);
  }

  HealthCheckResult healthCheck() {
    final issues = <HealthIssue>[];
    final tokenColumns = _templateColumns();
    for (var rowIndex = 0; rowIndex < value.rows.length; rowIndex++) {
      final row = value.rows[rowIndex];
      if (row.skipped) {
        continue;
      }
      for (final column in tokenColumns) {
        if ((row.values[column] ?? '').trim().isEmpty) {
          issues.add(
            HealthIssue(
              title: 'Blank cell',
              description: 'Row ${rowIndex + 1} is missing “$column”.',
              severity: HealthSeverity.warning,
              rowIndex: rowIndex,
              column: column,
            ),
          );
        }
      }
    }
    final names = <String, int>{};
    for (var i = 0; i < value.rows.length; i++) {
      final name = value.rows[i].values['Name']?.trim();
      if (name == null || name.isEmpty) {
        continue;
      }
      if (names.containsKey(name.toLowerCase())) {
        issues.add(
          HealthIssue(
            title: 'Duplicate name',
            description: '“$name” appears more than once.',
            severity: HealthSeverity.warning,
            rowIndex: i,
            column: 'Name',
          ),
        );
      }
      names[name.toLowerCase()] = i;
    }
    final headers = this.headers.toSet();
    for (final column in tokenColumns) {
      if (!headers.contains(column)) {
        issues.add(
          HealthIssue(
            title: 'Missing column',
            description:
                'The design references “$column”, but it is not in the data.',
            severity: HealthSeverity.error,
            column: column,
          ),
        );
      }
    }
    for (final column in headers
        .difference(tokenColumns)
        .where((item) => item != 'Bg')) {
      issues.add(
        HealthIssue(
          title: 'Unused column',
          description:
              '“$column” is imported but not placed on the certificate.',
          severity: HealthSeverity.info,
          column: column,
        ),
      );
    }
    final filtered =
        issues.where((issue) => !ignoredIssues.contains(issue.key)).toList();
    return HealthCheckResult(filtered);
  }

  void ignoreIssue(String key) {
    ignoredIssues.add(key);
  }

  void unignoreIssue(String key) {
    ignoredIssues.remove(key);
  }

  void addColumn(String name, {String defaultValue = ''}) {
    _mutate((current) {
      final rows = [
        for (final row in current.rows)
          row.copyWith(values: {...row.values, name: defaultValue}),
      ];
      return current.copyWith(rows: rows);
    }, record: true);
  }

  void deleteRow(int index) {
    _mutate((current) {
      final rows = [...current.rows]..removeAt(index);
      return current.copyWith(rows: rows);
    }, record: true);
  }

  void addEmptyRow() {
    _mutate((current) {
      final values = {for (final h in headers) h: ''};
      return current.copyWith(
        rows: [...current.rows, CertificateRow(values: values)],
      );
    }, record: true);
  }

  void bringForward() {
    final id = selectedElementId.value;
    if (id == null) return;
    _mutate((current) {
      final list = [...current.masterElements];
      final index = list.indexWhere((e) => e.id == id);
      if (index >= 0 && index < list.length - 1) {
        final item = list.removeAt(index);
        list.insert(index + 1, item);
        return current.copyWith(masterElements: list);
      }
      return current;
    }, record: true);
  }

  void sendBackward() {
    final id = selectedElementId.value;
    if (id == null) return;
    _mutate((current) {
      final list = [...current.masterElements];
      final index = list.indexWhere((e) => e.id == id);
      if (index > 0) {
        final item = list.removeAt(index);
        list.insert(index - 1, item);
        return current.copyWith(masterElements: list);
      }
      return current;
    }, record: true);
  }

  void bringToFront() {
    final id = selectedElementId.value;
    if (id == null) return;
    _mutate((current) {
      final list = [...current.masterElements];
      final index = list.indexWhere((e) => e.id == id);
      if (index >= 0 && index < list.length - 1) {
        final item = list.removeAt(index);
        list.add(item);
        return current.copyWith(masterElements: list);
      }
      return current;
    }, record: true);
  }

  void sendToBack() {
    final id = selectedElementId.value;
    if (id == null) return;
    _mutate((current) {
      final list = [...current.masterElements];
      final index = list.indexWhere((e) => e.id == id);
      if (index > 0) {
        final item = list.removeAt(index);
        list.insert(0, item);
        return current.copyWith(masterElements: list);
      }
      return current;
    }, record: true);
  }

  void alignSelected({
    bool? left,
    bool? centerH,
    bool? right,
    bool? top,
    bool? middleV,
    bool? bottom,
  }) {
    updateSelected((element) {
      final r = element.rect;
      double l = r.left;
      double t = r.top;
      if (left == true) l = 0.05;
      if (centerH == true) l = (1.0 - r.width) / 2;
      if (right == true) l = 0.95 - r.width;
      if (top == true) t = 0.05;
      if (middleV == true) t = (1.0 - r.height) / 2;
      if (bottom == true) t = 0.95 - r.height;
      return element.copyWith(
        rect: Rect.fromLTWH(
          l.clamp(0.0, 1.0 - r.width),
          t.clamp(0.0, 1.0 - r.height),
          r.width,
          r.height,
        ),
      );
    });
  }

  void nudgeSelected(double dx, double dy) {
    updateSelected((element) {
      final r = element.rect;
      final newL = (r.left + dx).clamp(0.0, 1.0 - r.width);
      final newT = (r.top + dy).clamp(0.0, 1.0 - r.height);
      return element.copyWith(
        rect: Rect.fromLTWH(newL, newT, r.width, r.height),
      );
    });
  }

  void duplicateSelected() {
    final element = selectedElement;
    if (element == null) return;
    _mutate((current) {
      final newId =
          '${element.type.name}_${DateTime.now().microsecondsSinceEpoch}';
      final offsetRect = Rect.fromLTWH(
        (element.rect.left + 0.03).clamp(0.0, 1.0 - element.rect.width),
        (element.rect.top + 0.03).clamp(0.0, 1.0 - element.rect.height),
        element.rect.width,
        element.rect.height,
      );
      final copy = element.copyWith(id: newId, rect: offsetRect);
      selectedElementId.value = newId;
      return current.copyWith(
        masterElements: [...current.masterElements, copy],
      );
    }, record: true);
  }

  Future<void> replaceSelectedImage() async {
    final element = selectedElement;
    if (element == null || element.type != CertificateElementType.image) return;
    final picked = await FilePicker.pickFile(type: FileType.image);
    if (picked == null || picked.path == null) {
      return;
    }
    final copied = await repository.copyAsset(
      value.id,
      File(picked.path!),
    );
    await reloadImages();
    updateSelected(
      (item) => item.copyWith(
        assetPath: copied.path,
        template: picked.name,
      ),
    );
    await reloadImages();
  }

  Set<String> _templateColumns() {
    final columns = <String>{};
    final regex = RegExp(r'\{([^}|:#]+)(?:\|[^}]+)?\}');
    for (final element in value.masterElements) {
      for (final match in regex.allMatches(element.template)) {
        final token = match.group(1)?.trim();
        if (token != null &&
            !{
              'ABC',
              'abc',
              'today',
              'date+',
              'day',
              'month',
              'year',
              'weekday',
            }.contains(token)) {
          columns.add(token);
        }
      }
    }
    return columns;
  }

  void updateSelected(
    CertificateElement Function(CertificateElement element) update,
  ) {
    final element = selectedElement;
    if (element == null || element.locked) {
      return;
    }
    _mutate((current) {
      final updated = update(element);
      if (scope.value == EditScope.allPages) {
        return current.copyWith(
          masterElements: [
            for (final item in current.masterElements)
              item.id == element.id ? updated : item,
          ],
        );
      }
      return _withPageOverride(current, selectedPage.value, updated);
    }, record: true);
  }

  void moveSelected(Offset delta) {
    final pageSize = value.pageSize;
    snapGuide.value = null;
    updateSelected((element) {
      var rect = element.rect.translate(
        delta.dx / pageSize.width,
        delta.dy / pageSize.height,
      );
      if ((rect.center.dx - .5).abs() < .012) {
        rect = Rect.fromCenter(
          center: Offset(.5, rect.center.dy),
          width: rect.width,
          height: rect.height,
        );
        snapGuide.value = SnapGuide.verticalCenter;
      }
      if ((rect.center.dy - .5).abs() < .012) {
        rect = Rect.fromCenter(
          center: Offset(rect.center.dx, .5),
          width: rect.width,
          height: rect.height,
        );
        snapGuide.value = SnapGuide.horizontalCenter;
      }
      return element.copyWith(rect: _clampRect(rect));
    });
  }

  void resizeSelected(Offset delta, {bool scaleText = false}) {
    final pageSize = value.pageSize;
    updateSelected((element) {
      final width =
          (element.rect.width + delta.dx / pageSize.width)
              .clamp(.04, 1.0)
              .toDouble();
      final height =
          (element.rect.height + delta.dy / pageSize.height)
              .clamp(.03, 1.0)
              .toDouble();
      final rect = Rect.fromLTWH(
        element.rect.left,
        element.rect.top,
        width,
        height,
      );
      return element.copyWith(
        rect: _clampRect(rect),
        fontSize:
            scaleText
                ? (element.fontSize + delta.dy / 5).clamp(8, 160).toDouble()
                : element.fontSize,
      );
    });
  }

  void rotateSelected(double radians) {
    updateSelected((element) {
      final snapAngles = [
        0.0,
        .7853981634,
        1.5707963268,
        -0.7853981634,
        -1.5707963268,
      ];
      final snapped = snapAngles.firstWhereOrNull(
        (angle) => (radians - angle).abs() < .07,
      );
      return element.copyWith(rotation: snapped ?? radians);
    });
  }

  Rect _clampRect(Rect rect) {
    final left = rect.left.clamp(0.0, 1.0 - rect.width).toDouble();
    final top = rect.top.clamp(0.0, 1.0 - rect.height).toDouble();
    return Rect.fromLTWH(left, top, rect.width, rect.height);
  }

  CertificateProject _withPageOverride(
    CertificateProject current,
    int page,
    CertificateElement element,
  ) {
    final overrides = {
      for (final entry in current.pageOverrides.entries)
        entry.key: {...entry.value},
    };
    overrides[page] = {...(overrides[page] ?? {}), element.id: element};
    return current.copyWith(pageOverrides: overrides);
  }

  void resetSelectedToMaster() {
    final id = selectedElementId.value;
    if (id == null) {
      return;
    }
    _mutate((current) {
      final overrides = {
        for (final entry in current.pageOverrides.entries)
          entry.key: {...entry.value},
      };
      overrides[selectedPage.value]?.remove(id);
      overrides.removeWhere((_, value) => value.isEmpty);
      return current.copyWith(pageOverrides: overrides);
    }, record: true);
  }

  void resetPage() {
    _mutate((current) {
      final overrides = {
        for (final entry in current.pageOverrides.entries)
          entry.key: {...entry.value},
      }..remove(selectedPage.value);
      return current.copyWith(pageOverrides: overrides);
    }, record: true);
  }

  void promoteSelectedToMaster() {
    final element = selectedElement;
    if (element == null) {
      return;
    }
    _mutate((current) {
      final exists = current.masterElements.any(
        (item) => item.id == element.id,
      );
      final master =
          exists
              ? [
                for (final item in current.masterElements)
                  item.id == element.id ? element : item,
              ]
              : [...current.masterElements, element];
      final overrides = {
        for (final entry in current.pageOverrides.entries)
          entry.key: {...entry.value},
      };
      overrides[selectedPage.value]?.remove(element.id);
      return current.copyWith(masterElements: master, pageOverrides: overrides);
    }, record: true);
  }

  void deleteSelected() {
    final id = selectedElementId.value;
    if (id == null) {
      return;
    }
    _mutate((current) {
      selectedElementId.value = null;
      return current.copyWith(
        masterElements:
            current.masterElements.where((item) => item.id != id).toList(),
        pageOverrides: current.pageOverrides.map(
          (key, value) => MapEntry(key, {...value}..remove(id)),
        ),
      );
    }, record: true);
  }

  Future<void> uploadFont() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['ttf', 'otf'],
    );
    if (picked?.path == null) {
      return;
    }
    final copied = await repository.copyFont(value.id, File(picked!.path!));
    final family = await FontManager.loadCustomFont(copied);
    updateSelected((element) => element.copyWith(fontFamily: family));
  }

  void undo() {
    if (_history.length <= 1) {
      return;
    }
    _future.add(_history.removeLast());
    _restore(_history.last);
  }

  void redo() {
    if (_future.isEmpty) {
      return;
    }
    final next = _future.removeLast();
    _history.add(next);
    _restore(next);
  }

  void _restore(String json) {
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    project.value = CertificateProject.fromJson(
      projectJson: (decoded['project'] as Map).cast<String, dynamic>(),
      dataJson: (decoded['data'] as Map).cast<String, dynamic>(),
    );
    _scheduleSave();
  }

  void _mutate(
    CertificateProject Function(CertificateProject current) change, {
    bool record = false,
  }) {
    if (record) {
      _pushHistory();
    }
    project.value = change(value);
    _scheduleSave();
  }

  void _pushHistory() {
    _history.add(
      jsonEncode({
        'project': value.toProjectJson(),
        'data': value.toDataJson(),
      }),
    );
    if (_history.length > AppConstants.maxUndoSteps) {
      _history.removeAt(0);
    }
    _future.clear();
  }
}

extension _FirstWhereOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    return iterator.moveNext() ? iterator.current : null;
  }
}
