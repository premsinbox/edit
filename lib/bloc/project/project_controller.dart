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
import '../../core/utils/image_source_picker.dart';
import '../../data/models/background_image_model.dart';
import '../../data/models/certificate_element.dart';
import '../../data/models/certificate_project.dart';
import '../../data/models/certificate_row.dart';
import '../../data/models/crop_data.dart';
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
       step =
           (initialStep ??
                   (initialProject.backgrounds.isEmpty
                       ? ProjectStep.images
                       : initialProject.activeRows.isEmpty
                       ? ProjectStep.data
                       : ProjectStep.design))
               .obs;

  final ProjectRepository repository;
  final Rx<CertificateProject> project;
  final Rx<ProjectStep> step;
  final selectedPage = 0.obs;
  final activeBackgroundId = RxnString();
  final selectedElementId = RxnString();
  final scope = EditScope.allPages.obs;
  final contextPanel = ContextPanel.insert.obs;
  final zoom = 1.0.obs;
  final canvasTransform = TransformationController();
  Size canvasViewport = Size.zero;
  bool _canvasGesture = false;
  final snapGuide = Rxn<SnapGuide>();
  final images = <String, ui.Image>{}.obs;
  final workbook = Rxn<ImportedWorkbook>();
  final selectedSheetIndex = 0.obs;
  final headerRow = 0.obs;
  final importAllSheets = false.obs;
  final importing = false.obs;
  final importError = RxnString();
  final addingImage = false.obs;
  final autosaving = false.obs;
  final ignoredIssues = <String>{}.obs;

  final _debouncer = Debouncer(AppConstants.autosaveDelay);
  final _history = <String>[];
  final _future = <String>[];
  Future<void> _saveQueue = Future.value();
  int _pendingSaves = 0;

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
  bool get hasData => activeRows.isNotEmpty;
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
    if (scope.value == EditScope.allPages) {
      final master = value.masterElements.firstWhereOrNull(
        (item) => item.id == id,
      );
      if (master != null) return master;
    }
    return elementsForSelectedPage().firstWhereOrNull((item) => item.id == id);
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    canvasTransform.addListener(_trackCanvasZoom);
    reloadImages();
    _pushHistory();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    canvasTransform.removeListener(_trackCanvasZoom);
    canvasTransform.dispose();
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
      for (final background in value.pageBackgroundOverrides.values)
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
    return ui.instantiateImageCodec(bytes).then((codec) async {
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    });
  }

  Future<void> flushAutosave({String? snapshotLabel}) {
    final snapshot = value;
    _pendingSaves++;
    autosaving.value = true;
    final task = _saveQueue.then((_) async {
      await repository.saveProject(snapshot);
      if (snapshotLabel != null) {
        await repository.snapshot(snapshot, snapshotLabel);
      }
    });
    // A failed save must not block later retries or overlap atomic file writes.
    _saveQueue = task.catchError((Object _) {});
    return task.whenComplete(() {
      _pendingSaves--;
      autosaving.value = _pendingSaves > 0;
    });
  }

  void _scheduleSave() {
    _debouncer(() => flushAutosave());
  }

  void _trackCanvasZoom() {
    zoom.value = canvasTransform.value.getMaxScaleOnAxis();
  }

  void fitCanvas() => canvasTransform.value = Matrix4.identity();

  void setCanvasZoom(double value) {
    final target = value.clamp(.25, 6.0);
    final center = Offset(canvasViewport.width / 2, canvasViewport.height / 2);
    final scene = canvasTransform.toScene(center);
    canvasTransform.value =
        Matrix4.identity()
          ..translateByDouble(center.dx, center.dy, 0, 1)
          ..scaleByDouble(target, target, 1, 1)
          ..translateByDouble(-scene.dx, -scene.dy, 0, 1);
  }

  void beginCanvasGesture() {
    _canvasGesture = true;
  }

  void endCanvasGesture() {
    if (!_canvasGesture) return;
    _canvasGesture = false;
    _pushHistory();
    snapGuide.value = null;
  }

  void setSelectedRect(Rect rect) =>
      updateSelected((element) => element.copyWith(rect: _clampRect(rect)));

  void setStep(ProjectStep next) {
    step.value = next;
  }

  void selectPage(int index) {
    if (activeRows.isEmpty) {
      selectedPage.value = 0;
      return;
    }
    selectedPage.value = index.clamp(0, activeRows.length - 1).toInt();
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
      if (scope.value == EditScope.thisPageOnly) {
        return _withPageOverride(current, selectedPage.value, element);
      }
      return current.copyWith(
        masterElements: [...current.masterElements, element],
      );
    }, record: true);
  }

  Future<void> addImageElement() async {
    if (addingImage.value) return;
    addingImage.value = true;
    try {
      final insertScope = scope.value;
      final insertPage = selectedPage.value;
      final picked = await ImageSourcePicker.pick(
        title:
            insertScope == EditScope.allPages
                ? 'Add image to all pages'
                : 'Add image to page ${insertPage + 1}',
      );
      if (picked == null) return;
      await addImageFromFile(
        picked,
        targetScope: insertScope,
        pageIndex: insertPage,
      );
    } catch (_) {
      Get.snackbar(
        'Image could not be added',
        'Choose a valid PNG or JPG image and try again.',
      );
    } finally {
      addingImage.value = false;
    }
  }

  Future<void> addImageFromFile(
    File source, {
    EditScope? targetScope,
    int? pageIndex,
  }) async {
    final insertScope = targetScope ?? scope.value;
    final insertPage = pageIndex ?? selectedPage.value;
    final copied = await repository.copyAsset(value.id, source);
    final decoded = await _decodeImage(await copied.readAsBytes());
    images[copied.path] = decoded;
    _mutate((current) {
      final element = CertificateElement(
        id: 'image_${DateTime.now().microsecondsSinceEpoch}',
        type: CertificateElementType.image,
        template: p.basename(source.path),
        assetPath: copied.path,
        rect: const Rect.fromLTWH(.38, .68, .24, .16),
      );
      selectedElementId.value = element.id;
      contextPanel.value = ContextPanel.image;
      if (insertScope == EditScope.thisPageOnly) {
        return _withPageOverride(current, insertPage, element);
      }
      return current.copyWith(
        masterElements: [...current.masterElements, element],
      );
    }, record: true);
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
      if (scope.value == EditScope.thisPageOnly) {
        return _withPageOverride(current, selectedPage.value, element);
      }
      return current.copyWith(
        masterElements: [...current.masterElements, element],
      );
    }, record: true);
    await reloadImages();
  }

  Future<void> uploadBackgrounds() async {
    if (addingImage.value) return;
    addingImage.value = true;
    try {
      final picked = await ImageSourcePicker.pick(title: 'Add master image');
      if (picked == null) return;
      final copied = await repository.copyAsset(value.id, picked);
      final decoded = await _decodeImage(await copied.readAsBytes());
      images[copied.path] = decoded;
      final background = BackgroundImageModel(
        id: 'bg_${DateTime.now().microsecondsSinceEpoch}',
        name: p.basename(picked.path),
        path: copied.path,
      );
      activeBackgroundId.value = background.id;
      _mutate(
        (current) => current.copyWith(
          backgrounds:
              current.pairingMode == BackgroundPairingMode.oneForAll
                  ? [background, ...current.backgrounds]
                  : [...current.backgrounds, background],
          // Preserve the aspect ratio of the first master rather than stretching it to A4.
          pageSize:
              current.backgrounds.isEmpty
                  ? Size(1123, 1123 * decoded.height / decoded.width)
                  : current.pageSize,
        ),
        record: true,
      );
    } catch (_) {
      Get.snackbar(
        'Master image could not be added',
        'Choose a valid PNG or JPG image and try again.',
      );
    } finally {
      addingImage.value = false;
    }
  }

  BackgroundImageModel? get backgroundForSelectedPage => CertificatePainter(
    project: value,
    pageIndex: selectedPage.value,
    images: images,
  ).backgroundForPage(
    activeRows.isEmpty
        ? const CertificateRow(values: {})
        : activeRows[selectedPage.value],
    selectedPage.value,
  );

  void selectBackground(String id) {
    activeBackgroundId.value = id;
    if (scope.value == EditScope.thisPageOnly && hasData) {
      final background = value.backgrounds.firstWhere((item) => item.id == id);
      _mutate(
        (current) => current.copyWith(
          pageBackgroundOverrides: {
            ...current.pageBackgroundOverrides,
            selectedPage.value: background,
          },
        ),
        record: true,
      );
      return;
    }
    if (value.pairingMode == BackgroundPairingMode.oneForAll) {
      _mutate(
        (current) => current.copyWith(
          backgrounds: [
            ...current.backgrounds
                .where((item) => item.id == id)
                .map((item) => item.copyWith(selected: true)),
            ...current.backgrounds.where((item) => item.id != id),
          ],
        ),
        record: true,
      );
    }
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
        backgrounds:
            current.backgrounds.where((item) => item.id != id).toList(),
        pageBackgroundOverrides: {...current.pageBackgroundOverrides}
          ..removeWhere((page, background) => background.id == id),
      );
    }, record: true);
  }

  void updateBackground(BackgroundImageModel updated) {
    _mutate((current) {
      if (scope.value == EditScope.thisPageOnly && hasData) {
        return current.copyWith(
          pageBackgroundOverrides: {
            ...current.pageBackgroundOverrides,
            selectedPage.value: updated,
          },
        );
      }
      return _applyBackgroundToAll(current, updated);
    }, record: !_canvasGesture);
  }

  CertificateProject _applyBackgroundToAll(
    CertificateProject current,
    BackgroundImageModel updated, {
    bool cropOnly = false,
  }) {
    BackgroundImageModel apply(BackgroundImageModel source) => source.copyWith(
      crop: updated.crop,
      flipX: cropOnly ? source.flipX : updated.flipX,
      flipY: cropOnly ? source.flipY : updated.flipY,
      effect: cropOnly ? source.effect : updated.effect,
    );
    return current.copyWith(
      backgrounds: current.backgrounds.map(apply).toList(),
      // Keep each page's chosen source image while sharing the crop and effects.
      pageBackgroundOverrides: current.pageBackgroundOverrides.map(
        (page, background) => MapEntry(page, apply(background)),
      ),
    );
  }

  void applyBackgroundToAll(BackgroundImageModel background) {
    _mutate(
      (current) => _applyBackgroundToAll(current, background, cropOnly: true),
      record: true,
    );
  }

  void resetPageBackground() {
    _mutate(
      (current) => current.copyWith(
        pageBackgroundOverrides: {...current.pageBackgroundOverrides}
          ..remove(selectedPage.value),
      ),
      record: true,
    );
  }

  void setPairingMode(BackgroundPairingMode mode) {
    _mutate((current) => current.copyWith(pairingMode: mode), record: true);
  }

  void setPairingColumn(String column) {
    _mutate((current) => current.copyWith(pairingColumn: column), record: true);
  }

  Future<void> importDataFile() async {
    if (importing.value) return;
    importing.value = true;
    importError.value = null;
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'csv', 'tsv'],
      );
      if (picked.isEmpty) return;
      final sheets = <ImportedSheet>[];
      for (final file in picked) {
        final bytes = await file.readAsBytes();
        final parsed = await TabularParser.parseBytes(
          bytes: bytes,
          fileName: file.name,
        );
        sheets.addAll(
          parsed.sheets.map(
            (sheet) => ImportedSheet(
              name: '${file.name} • ${sheet.name}',
              rows: sheet.rows,
            ),
          ),
        );
      }
      if (sheets.every((sheet) => sheet.rows.isEmpty)) {
        throw const FormatException('The selected files contain no rows.');
      }
      selectedSheetIndex.value = 0;
      headerRow.value = 0;
      importAllSheets.value = picked.length > 1;
      workbook.value = ImportedWorkbook(sheets: sheets);
    } catch (error) {
      importError.value =
          error is FormatException
              ? error.message.toString()
              : 'Could not read this file. Use a valid CSV, TSV or .xlsx workbook.';
    } finally {
      importing.value = false;
    }
  }

  bool commitWorkbook() {
    final book = workbook.value;
    if (book == null || book.sheets.isEmpty) return false;
    final sheets =
        importAllSheets.value
            ? book.sheets
            : [book.sheets[selectedSheetIndex.value]];
    final records = [
      for (final sheet in sheets) ...sheet.recordsAt(headerRow.value),
    ];
    if (records.isEmpty) {
      importError.value =
          'No data rows below this header. Select the correct header row.';
      return false;
    }
    final columns = {for (final row in records) ...row.keys};
    final rows = [
      for (final record in records)
        CertificateRow(
          values: {for (final column in columns) column: record[column] ?? ''},
        ),
    ];
    _mutate(
      (current) => current.copyWith(
        rows: rows,
        pageOverrides: {},
        pageBackgroundOverrides: {},
      ),
      record: true,
    );
    selectedPage.value = 0;
    selectedElementId.value = null;
    scope.value = EditScope.allPages;
    importError.value = null;
    workbook.value = null;
    return true;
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
      return current.copyWith(
        rows: rows,
        pageOverrides: _remapOverrides(current, rows),
        pageBackgroundOverrides: _remapPageMap(
          current,
          rows,
          current.pageBackgroundOverrides,
        ),
      );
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
      return current.copyWith(
        rows: rows,
        pageOverrides: _remapOverrides(current, rows),
        pageBackgroundOverrides: _remapPageMap(
          current,
          rows,
          current.pageBackgroundOverrides,
        ),
      );
    }, record: true);
  }

  Map<int, Map<String, CertificateElement>> _remapOverrides(
    CertificateProject current,
    List<CertificateRow> rows,
  ) {
    return _remapPageMap(current, rows, current.pageOverrides);
  }

  Map<int, T> _remapPageMap<T>(
    CertificateProject current,
    List<CertificateRow> rows,
    Map<int, T> overrides,
  ) {
    final oldActive = current.activeRows;
    final nextActive = rows.where((row) => !row.skipped).toList();
    return {
      for (final entry in overrides.entries)
        if (entry.key < oldActive.length &&
            nextActive.contains(oldActive[entry.key]))
          nextActive.indexOf(oldActive[entry.key]): entry.value,
    };
  }

  void addDataRow(Map<String, String> values) {
    final columns = {...headers, ...values.keys};
    _mutate(
      (current) => current.copyWith(
        rows: [
          for (final row in current.rows)
            row.copyWith(
              values: {
                for (final column in columns) column: row.values[column] ?? '',
              },
            ),
          CertificateRow(
            values: {
              for (final column in columns)
                column: values[column]?.trim() ?? '',
            },
            edited: true,
          ),
        ],
      ),
      record: true,
    );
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
      if (scope.value == EditScope.thisPageOnly) {
        return _withPageOverride(current, selectedPage.value, copy);
      }
      return current.copyWith(
        masterElements: [...current.masterElements, copy],
      );
    }, record: true);
  }

  Future<void> replaceSelectedImage() async {
    final element = selectedElement;
    if (element == null || element.type != CertificateElementType.image) return;
    final picked = await ImageSourcePicker.pick(title: 'Replace image');
    if (picked == null) {
      return;
    }
    final copied = await repository.copyAsset(value.id, picked);
    await reloadImages();
    updateSelected(
      (item) => item.copyWith(
        assetPath: copied.path,
        template: p.basename(picked.path),
        crop: const CropData(),
      ),
    );
    await reloadImages();
  }

  Set<String> _templateColumns() {
    final columns = <String>{};
    final regex = RegExp(r'\{([^}]+)\}');
    final builtIns = {
      '#',
      'ABC',
      'abc',
      'today',
      'date+',
      'day',
      'month',
      'year',
      'weekday',
    };
    for (final element in [
      ...value.masterElements,
      for (final page in value.pageOverrides.values) ...page.values,
    ]) {
      for (final match in regex.allMatches(element.template)) {
        final token = match.group(1)!.split('|').first.trim();
        if (headers.contains(token) ||
            (!builtIns.contains(token) && !token.startsWith('#:'))) {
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
    if (element == null) return;
    final updated = update(element);
    if (element.locked && updated.locked) return;
    _mutate((current) {
      if (scope.value == EditScope.allPages) {
        return current.copyWith(
          masterElements: [
            for (final item in current.masterElements)
              item.id == element.id ? updated : item,
            if (!current.masterElements.any((item) => item.id == element.id))
              updated,
          ],
          pageOverrides: current.pageOverrides.map(
            (page, items) => MapEntry(page, {...items}..remove(element.id)),
          ),
        );
      }
      return _withPageOverride(current, selectedPage.value, updated);
    }, record: !_canvasGesture);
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
      return current.copyWith(
        pageOverrides: overrides,
        pageBackgroundOverrides: {...current.pageBackgroundOverrides}
          ..remove(selectedPage.value),
      );
    }, record: true);
  }

  void applySelectedCropToAll() {
    final element = selectedElement;
    if (element == null || element.locked) return;
    final master = value.masterElements.firstWhereOrNull(
      (item) => item.id == element.id,
    );
    if (master == null) {
      promoteSelectedToMaster();
      return;
    }
    _mutate(
      (current) => current.copyWith(
        masterElements: [
          for (final item in current.masterElements)
            item.id == element.id ? item.copyWith(crop: element.crop) : item,
        ],
        pageOverrides: current.pageOverrides.map(
          (page, items) => MapEntry(page, {
            for (final entry in items.entries)
              entry.key:
                  entry.key == element.id
                      ? entry.value.copyWith(crop: element.crop)
                      : entry.value,
          }),
        ),
      ),
      record: true,
    );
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
      for (final page in overrides.values) {
        page.remove(element.id);
      }
      scope.value = EditScope.allPages;
      return current.copyWith(masterElements: master, pageOverrides: overrides);
    }, record: true);
  }

  void deleteSelected() {
    final id = selectedElementId.value;
    if (id == null) {
      return;
    }
    _mutate((current) {
      final element = selectedElement;
      selectedElementId.value = null;
      if (scope.value == EditScope.thisPageOnly && element != null) {
        return _withPageOverride(
          current,
          selectedPage.value,
          element.copyWith(hidden: true),
        );
      }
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
    selectedPage.value = selectedPage.value.clamp(
      0,
      activeRows.isEmpty ? 0 : activeRows.length - 1,
    );
    selectedElementId.value = null;
    unawaited(reloadImages());
    _scheduleSave();
  }

  void _mutate(
    CertificateProject Function(CertificateProject current) change, {
    bool record = false,
  }) {
    project.value = change(value);
    if (record) {
      _pushHistory();
    }
    final maxPage = activeRows.isEmpty ? 0 : activeRows.length - 1;
    selectedPage.value = selectedPage.value.clamp(0, maxPage);
    _scheduleSave();
  }

  void _pushHistory() {
    final state = jsonEncode({
      'project': value.toProjectJson(),
      'data': value.toDataJson(),
    });
    if (_history.isNotEmpty && _history.last == state) return;
    _history.add(state);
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
