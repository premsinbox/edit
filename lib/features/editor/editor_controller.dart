import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:path/path.dart' as paths;
import 'qr_editor.dart';
import 'shape_picker.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';
import '../../domain/entities/project.dart';
import '../../domain/entities/element_geometry.dart';
import '../../core/utils/feedback.dart';
import '../../core/utils/variables.dart';
import '../../core/utils/text_layout.dart';
import '../../core/widgets/app_sheet.dart';
import '../../data/services/app_settings.dart';
import '../../data/services/certificate_renderer.dart';
import 'project_flow_controller.dart';
import 'watermark_editor.dart';

class EditorController extends GetxController {
  final flow = Get.find<ProjectFlowController>();
  bool Function() captureContext() {
    final project = flow.p, scope = flow.scope, row = flow.recipient?.id;
    return () =>
        !isClosed &&
        identical(flow.project.value, project) &&
        flow.scope == scope &&
        flow.recipient?.id == row;
  }

  final selectedLayer = Rxn<LayerModel>();
  final editingText = false.obs, textPanel = ''.obs;
  final nudgeStep = 1.obs;
  final inlineText = TextEditingController();
  final inlineFocus = FocusNode();
  String? _inlineLayer, _inlineRow, _inlineProject, _inlineColumn, _inlineScope;
  bool _inlineMixed = false, _typingRecorded = false;
  double _typingSize = 64;
  void beginTextEdit({bool selectAll = false}) {
    final layer = selectedLayer.value;
    if (layer == null || layer.type != 'text' || cropDraft.value != null) {
      return;
    }
    if (layer.locked) {
      notice('Layer is locked');
      return;
    }
    if (editingText.value && _inlineLayer == layer.id) {
      inlineFocus.requestFocus();
      return;
    }
    endTextEdit();
    _typingSize = layer.size;
    _inlineLayer = layer.id;
    _inlineRow = flow.recipient?.id;
    _inlineProject = flow.p.id;
    _inlineScope = flow.scope;
    _typingRecorded = false;
    final exact = RegExp(r'^\{([^{}|]+)\}$').firstMatch(layer.text);
    _inlineColumn =
        exact != null && flow.p.headers.contains(exact[1]) ? exact[1] : null;
    _inlineMixed =
        _inlineColumn == null &&
        Variables.pattern.hasMatch(layer.text) &&
        flow.recipient != null;
    final value = Variables.resolve(
      layer.text,
      flow.recipient?.cells ?? {},
      flow.page.value,
      flow.p.name,
    );
    inlineText.value = TextEditingValue(
      text: value,
      selection: TextSelection(
        baseOffset: selectAll ? 0 : value.length,
        extentOffset: value.length,
      ),
    );
    editingText.value = true;
    textPanel.value = '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!isClosed && editingText.value) {
        inlineFocus.requestFocus();
      }
    });
  }

  void updateInlineText(String value) {
    if (!editingText.value ||
        _inlineProject != flow.p.id ||
        _inlineLayer != selectedLayer.value?.id ||
        _inlineRow != flow.recipient?.id) {
      return;
    }
    if (selectedLayer.value?.locked == true) {
      return;
    }
    if (!_typingRecorded) {
      flow.snapshot();
      _typingRecorded = true;
    }
    if (_inlineColumn != null) {
      final row = flow.p.rows.where((r) => r.id == _inlineRow).firstOrNull;
      if (row == null) {
        return;
      }
      flow.change(() => row.cells[_inlineColumn!] = value, history: false);
      selectedLayer.value = fitted(
        flow.visibleLayers.firstWhere((l) => l.id == _inlineLayer).copy()
          ..size = _typingSize,
      );
    } else {
      if (_inlineMixed) {
        flow.pageOnly.value = true;
        _inlineScope = _inlineRow;
      }
      final layer = fitted(
        selectedLayer.value!.copy()
          ..text = value
          ..size = _typingSize,
      );
      flow.change(
        () => flow.p.changeLayer(layer, _inlineScope),
        history: false,
      );
      selectedLayer.value = layer;
    }
  }

  void endTextEdit({bool clearPanel = true}) {
    if (editingText.value) {
      inlineFocus.unfocus();
    }
    editingText.value = false;
    _inlineLayer = null;
    _typingRecorded = false;
    if (clearPanel) {
      textPanel.value = '';
    }
  }

  void showPanel(String panel) {
    if (textPanel.value == panel) {
      textPanel.value = '';
      return;
    }
    if (!const ['font', 'color', 'size'].contains(panel)) {
      endTextEdit(clearPanel: false);
    }
    textPanel.value = panel;
  }

  final cropDraft = Rxn<LayerModel>();
  final watermarkDraft = Rxn<LayerModel>();
  Future<void> watermark() => openWatermarkEditor(this);
  final cropZoom = 1.0.obs;
  List<double> _cropBase = const [0, 0, 1, 1];
  LayerModel? _gestureStart;
  String? _gestureScope;
  String? _gestureProject;
  bool _gestureRecorded = false;
  LayerModel? get displayLayer => cropDraft.value ?? selectedLayer.value;
  List<LayerModel> get renderLayers => [
    ...flow.visibleLayers
        .where((l) => watermarkDraft.value?.id != l.id)
        .map(
          (l) =>
              cropDraft.value?.id == l.id ? cropDraft.value!.copy() : fitted(l),
        ),
    if (watermarkDraft.value != null) watermarkDraft.value!.copy(),
  ];
  LayerModel fitted(LayerModel l) =>
      CanvasTextLayout.fit(l, flow.p, flow.recipient, flow.page.value);
  bool beginTransform({bool keepText = false}) {
    if (activePointers.length > 1) return false;
    _typingRecorded = false;
    if (!keepText) endTextEdit(clearPanel: false);
    final layer = selectedLayer.value;
    if (layer == null || cropDraft.value != null) {
      return false;
    }
    if (layer.locked) {
      notice('Layer is locked');
      return false;
    }
    _gestureStart = layer.copy();
    _gestureScope = flow.scope;
    _gestureProject = flow.p.id;
    _gestureRecorded = false;
    return true;
  }

  void updateTransform(
    LayerModel next, {
    ElementHandle? resizeHandle,
    Size? canvas,
  }) {
    if (editingText.value && next.size != selectedLayer.value?.size) {
      _typingSize = next.size;
    }
    next = fitted(next);
    if (resizeHandle != null &&
        canvas != null &&
        _gestureStart != null &&
        next.type == 'text') {
      final h = resizeHandle,
          original = ElementGeometry.rect(_gestureStart!, canvas);
      final anchor =
          original.center +
          ElementGeometry.rotate(
            Offset(-h.dx * original.width / 2, -h.dy * original.height / 2),
            next.angle,
          );
      final center =
          anchor +
          ElementGeometry.rotate(
            Offset(
              h.dx * next.w * canvas.width / 2,
              h.dy * next.h * canvas.height / 2,
            ),
            next.angle,
          );
      next.x = center.dx / canvas.width - next.w / 2;
      next.y = center.dy / canvas.height - next.h / 2;
    }
    if (_gestureStart == null ||
        _gestureStart!.locked ||
        activePointers.length > 1) {
      return;
    }
    if (_gestureProject != flow.p.id ||
        _gestureScope != flow.scope ||
        next.id != _gestureStart!.id) {
      endTransform();
      return;
    }
    if (jsonEncode(next.toJson()) ==
        jsonEncode(selectedLayer.value?.toJson())) {
      return;
    }
    if (!_gestureRecorded) {
      flow.snapshot();
      _gestureRecorded = true;
    }
    flow.change(() => flow.p.changeLayer(next, _gestureScope), history: false);
    selectedLayer.value = next.copy();
  }

  void endTransform() {
    _gestureStart = null;
    _gestureProject = null;
    _gestureRecorded = false;
  }

  Future<void> startCrop() async {
    final current = captureContext();
    final layer = selectedLayer.value;
    if (layer == null || !layer.isArtwork) {
      return;
    }
    if (layer.locked) {
      notice('Layer is locked');
      return;
    }
    final path =
        layer.column.isEmpty
            ? layer.path
            : flow.recipient?.cells[layer.column] ?? '';
    if (!images.containsKey(path)) {
      await loadImages();
    }
    if (selectedLayer.value?.id != layer.id || !current()) {
      return;
    }
    final image = images[path];
    if (image == null) {
      notice('This image is missing or unreadable');
      return;
    }
    endTransform();
    final ratio = layer.w * flow.p.ratio / layer.h;
    _cropBase = ImageCropGeometry.cover(
      [0, 0, 1, 1],
      image.width / image.height,
      ratio,
    );
    final draft =
        layer.copy()
          ..fit = 'cover'
          ..crop = ImageCropGeometry.cover(
            layer.crop,
            image.width / image.height,
            ratio,
          );
    cropDraft.value = draft;
    cropZoom.value = (_cropBase[2] / draft.crop[2]).clamp(1, 8);
  }

  void previewCrop(List<double> crop) {
    final layer = cropDraft.value?.copy();
    if (layer == null) {
      return;
    }
    final path =
        layer.column.isEmpty
            ? layer.path
            : flow.recipient?.cells[layer.column] ?? '';
    final image = images[path];
    final constrained = ImageCropGeometry.constrain(crop);
    layer.crop =
        image == null
            ? constrained
            : ImageCropGeometry.cover(
              constrained,
              image.width / image.height,
              layer.w * flow.p.ratio / layer.h,
            );
    cropDraft.value = layer;
    cropZoom.value = (_cropBase[2] / layer.crop[2]).clamp(1, 8);
  }

  void setCropZoom(double value) {
    final draft = cropDraft.value;
    if (draft == null) {
      return;
    }
    final next = value.clamp(1.0, 8.0);
    previewCrop(
      ImageCropGeometry.zoom(draft.crop, (next * draft.crop[2]) / _cropBase[2]),
    );
  }

  void resetCrop() {
    previewCrop(_cropBase);
  }

  void applyCrop() {
    final draft = cropDraft.value;
    if (draft == null) {
      return;
    }
    flow.saveLayer(draft);
    cropDraft.value = null;
    selectedLayer.value = draft.copy();
  }

  void cancelCrop() {
    cropDraft.value = null;
  }

  final zoom = 1.0.obs, snap = ''.obs;
  final snapX = Rxn<double>(), snapY = Rxn<double>();
  final images = <String, ui.Image>{}.obs;
  final transform = TransformationController();
  final activePointers = <int>{};
  @override
  void onInit() {
    super.onInit();
    loadImages();
  }

  int _imageRequest = 0;
  Future<void> loadImages() async {
    final request = ++_imageRequest;
    final loaded = await ImageCacheService.load(
      flow.p,
      size:
          Get.isRegistered<AppSettings>() &&
                  Get.find<AppSettings>().highQuality.value
              ? 4096
              : 1600,
      row: flow.recipient,
      index: flow.page.value,
      master: !flow.pageOnly.value,
    );
    if (request == _imageRequest && !isClosed) {
      images.assignAll(loaded);
    }
  }

  void select(LayerModel? l) {
    if (cropDraft.value != null) {
      return;
    }
    endTextEdit();
    endTransform();
    loadImages();
    selectedLayer.value = l == null ? null : fitted(l);
  }

  void refreshSelected() {
    endTextEdit();
    cancelCrop();
    endTransform();
    loadImages();
    final id = selectedLayer.value?.id;
    final layer = flow.visibleLayers.where((e) => e.id == id).firstOrNull;
    selectedLayer.value = layer == null ? null : fitted(layer);
  }

  void edit(
    void Function(LayerModel) update, {
    bool history = true,
    bool allowLocked = false,
  }) {
    if (activePointers.length > 1) {
      return;
    }
    final layer = selectedLayer.value?.copy();
    if (layer == null) {
      return;
    }
    if (layer.locked && !allowLocked) {
      notice('Layer is locked');
      return;
    }
    update(layer);
    if (layer.size != selectedLayer.value!.size) _typingSize = layer.size;
    if (editingText.value) {
      _typingRecorded = false;
    }
    final next = fitted(layer);
    flow.saveLayer(next, history: history);
    selectedLayer.value = next;
  }

  void addText([String text = 'Your Text']) {
    final l = fitted(
      LayerModel(
        id: newId(),
        text: text,
        size: 64,
        bold: true,
        h: .18,
        scaleText: true,
        preserveAspect: true,
      ),
    );
    final occupied =
        renderLayers
            .map((layer) => Rect.fromLTWH(layer.x, layer.y, layer.w, layer.h))
            .toList();
    for (final y in [.5, .82, .66, .34, .18]) {
      final candidate = Rect.fromLTWH(
        (1 - l.w) / 2,
        (y - l.h / 2).clamp(0.0, 1 - l.h),
        l.w,
        l.h,
      );
      if (!occupied.any((r) => r.overlaps(candidate.inflate(.015)))) {
        l.x = candidate.left;
        l.y = candidate.top;
        break;
      }
    }
    flow.saveLayer(l);
    select(l);
    beginTextEdit(selectAll: true);
  }

  Future<void> addImage({bool replace = false}) async {
    final current = captureContext(), selectedId = selectedLayer.value?.id;
    try {
      final file = await FilePicker.platform.pickFiles(type: FileType.image);
      if (file?.files.single.path == null || !current()) {
        return;
      }
      final path = await flow.repository.importAsset(file!.files.single.path!);
      if (!current()) return;
      await insertImage(
        path,
        name: file.files.single.name,
        replace: replace,
        selectedId: selectedId,
      );
    } catch (e) {
      notice('Could not add image: $e');
    }
  }

  Future<void> insertImage(
    String path, {
    String? name,
    bool replace = false,
    String type = 'image',
    String? selectedId,
  }) async {
    final current = captureContext();
    final image = await ImageCacheService.decode(path, 1600);
    final aspect = image.width / image.height;
    image.dispose();
    if (!current()) return;
    final old = replace ? selectedLayer.value : null;
    if (replace &&
        (old == null ||
            old.locked ||
            selectedId != null && selectedId != old.id)) {
      return;
    }
    var width = old?.w ?? .4, height = width * flow.p.ratio / aspect;
    final maxHeight = old?.h ?? .4;
    if (height > maxHeight) {
      height = maxHeight;
      width = height * aspect / flow.p.ratio;
    }
    final center =
        old == null
            ? const Offset(.5, .5)
            : Offset(old.x + old.w / 2, old.y + old.h / 2);
    final layer =
        (old?.copy() ?? LayerModel(id: newId(), type: type))
          ..path = path
          ..text = name ?? paths.basename(path)
          ..column = ''
          ..crop = [0, 0, 1, 1]
          ..fit = 'contain'
          ..preserveAspect = true
          ..w = width
          ..h = height
          ..x = center.dx - width / 2
          ..y = center.dy - height / 2;
    flow.saveLayer(layer);
    select(layer);
    await loadImages();
  }

  void toggleImageProportions() {
    final layer = selectedLayer.value;
    if (layer == null) return;
    final image =
        images[layer.column.isEmpty
            ? layer.path
            : flow.recipient?.cells[layer.column]];
    edit((l) {
      l.preserveAspect = !l.preserveAspect;
      l.fit = l.preserveAspect ? 'contain' : 'stretch';
      if (l.preserveAspect && image != null) {
        final ratio = image.width * l.crop[2] / (image.height * l.crop[3]);
        final center = Offset(l.x + l.w / 2, l.y + l.h / 2);
        final height = l.w * flow.p.ratio / ratio;
        if (height > l.h) {
          l.w = l.h * ratio / flow.p.ratio;
        } else {
          l.h = height;
        }
        l.x = center.dx - l.w / 2;
        l.y = center.dy - l.h / 2;
      }
    });
  }

  Future<void> addQr() async {
    final current = captureContext();
    final options = CodeOptions(enabled: true);
    final text = await openQrEditor(this, options: options);
    if (text == null || !current()) return;
    final l = LayerModel(
      id: newId(),
      type: 'qr',
      code: options,
      text: text,
      w: .2,
      h: .2 * flow.p.ratio,
      x: .4,
    );
    flow.saveLayer(l);
    select(l);
  }

  Future<void> addBarcode() async {
    final current = captureContext();
    final options = CodeOptions(
      enabled: true,
      kind: 'code128',
      margin: 10,
      label: true,
    );
    final text = await openQrEditor(this, options: options);
    if (text == null || !current()) return;
    final layer = LayerModel(
      id: newId(),
      type: 'barcode',
      text: text,
      x: .2,
      y: .4,
      w: .6,
      h: .2 * flow.p.ratio,
      color: 0xff000000,
      code: options,
      preserveAspect: false,
    );
    flow.saveLayer(layer);
    select(layer);
  }

  Future<void> editQr() async {
    final current = captureContext();
    final layer = selectedLayer.value;
    if (layer == null || layer.locked) return;
    final text = await openQrEditor(
      this,
      initial: layer.text,
      options: layer.code,
    );
    if (text != null && current() && selectedLayer.value?.id == layer.id) {
      edit((l) => l.text = text);
    }
  }

  Future<void> shape() async {
    final current = captureContext();
    final type = await openShapePicker();
    if (type == null || !current()) return;
    final l = LayerModel(
      id: newId(),
      type: 'shape',
      text: type,
      w: .24,
      h: (type == 'line' || type == 'arrow' ? .07 : .24) * flow.p.ratio,
      x: .38,
      y: .35,
      preserveAspect: ['circle', 'star', 'heart'].contains(type),
      color: 0xff008069,
      size: 3,
    );
    flow.saveLayer(l);
    select(l);
  }

  void move(Offset delta, Size size, {LayerModel? start}) {
    final l = start?.copy() ?? selectedLayer.value?.copy();
    if (l == null || l.locked) {
      return;
    }
    l.x = (l.x + delta.dx / size.width).clamp(-l.w + .02, .98);
    l.y = (l.y + delta.dy / size.height).clamp(-l.h + .02, .98);
    snap.value = '';
    snapX.value = null;
    snapY.value = null;
    for (final target in [0.0, .5, 1.0]) {
      final x =
          target == .5
              ? l.x + l.w / 2
              : target == 1
              ? l.x + l.w
              : l.x;
      if ((x - target).abs() < .012) {
        l.x =
            target -
            (target == .5
                ? l.w / 2
                : target == 1
                ? l.w
                : 0);
        snapX.value = target;
        snap.value = target == .5 ? 'Center snapped' : 'Edge snapped';
      }
      final y =
          target == .5
              ? l.y + l.h / 2
              : target == 1
              ? l.y + l.h
              : l.y;
      if ((y - target).abs() < .012) {
        l.y =
            target -
            (target == .5
                ? l.h / 2
                : target == 1
                ? l.h
                : 0);
        snapY.value = target;
        snap.value = target == .5 ? 'Center snapped' : 'Edge snapped';
      }
    }
    updateTransform(l);
  }

  void delete() {
    final l = selectedLayer.value;
    if (l == null) {
      return;
    }
    if (l.locked) {
      notice('Layer is locked');
      return;
    }
    flow.change(() => flow.p.deleteLayer(l.id, flow.scope));
    select(null);
  }

  void duplicate() {
    final l = selectedLayer.value?.copy();
    if (l == null) {
      return;
    }
    l.id = newId();
    l.x += .02;
    l.y += .02;
    l.locked = false;
    flow.saveLayer(l);
    select(l);
  }

  void reorderLayer(String id, bool forward) {
    final target = flow.visibleLayers.where((l) => l.id == id).firstOrNull;
    if (target == null) return;
    final before = selectedLayer.value?.id;
    selectedLayer.value = fitted(target);
    order(forward);
    final selected =
        flow.visibleLayers.where((l) => l.id == before).firstOrNull;
    selectedLayer.value = selected == null ? null : fitted(selected);
  }

  void order(bool forward) {
    final l = selectedLayer.value;
    if (l == null) {
      return;
    }
    if (flow.pageOnly.value && flow.scope != null) {
      flow.change(() {
        final ids = flow.visibleLayers.map((l) => l.id).toList();
        final i = ids.indexOf(l.id);
        final j = (i + (forward ? 1 : -1)).clamp(0, ids.length - 1);
        ids.removeAt(i);
        ids.insert(j, l.id);
        (flow.p.overrides[flow.scope!] ??= {})['__order__'] = {'ids': ids};
      });
      return;
    }
    flow.change(() {
      final list = flow.p.layers;
      final i = list.indexWhere((e) => e.id == l.id);
      if (i < 0) {
        return;
      }
      final j = (i + (forward ? 1 : -1)).clamp(0, list.length - 1);
      final moved = list.removeAt(i);
      list.insert(j, moved);
    });
  }

  void setZoom(double z) {
    zoom.value = z;
    transform.value = Matrix4.identity()..scaleByDouble(z, z, z, 1);
  }

  Future<void> signature({bool replace = false}) async {
    final current = captureContext(), selectedId = selectedLayer.value?.id;
    final points = <Offset?>[];
    var drawingSize = const Size(500, 240);
    final result = await showAppSheet<bool>(
      'Draw your signature',
      StatefulBuilder(
        builder:
            (context, set) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 220,
                  width: 500,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      drawingSize = constraints.biggest;
                      return GestureDetector(
                        onPanStart:
                            (d) => set(() => points.add(d.localPosition)),
                        onPanUpdate:
                            (d) => set(() => points.add(d.localPosition)),
                        onPanEnd: (_) => points.add(null),
                        child: Container(
                          color: Colors.white,
                          child: CustomPaint(
                            painter: SignaturePainter(points),
                            size: drawingSize,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => set(points.clear),
                      child: const Text('Clear'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () {
                        if (points.whereType<Offset>().length < 2) {
                          notice('Draw a signature first');
                          return;
                        }
                        Get.back(result: true);
                      },
                      child: const Text('Use signature'),
                    ),
                  ],
                ),
              ],
            ),
      ),
    );
    if (result != true || !current()) {
      return;
    }
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(500 / drawingSize.width, 240 / drawingSize.height);
    SignaturePainter(points).paint(canvas, const Size(500, 240));
    final picture = recorder.endRecording();
    final image = await picture.toImage(500, 240);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = flow.repository.root;
    final file = File('${dir.path}/${newId()}_signature.png');
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
    picture.dispose();
    if (!current()) {
      await file.delete();
      return;
    }
    await insertImage(
      file.path,
      selectedId: selectedId,
      name: 'Signature',
      type: 'signature',
      replace: replace,
    );
  }

  @override
  void onClose() {
    endTextEdit();
    inlineText.dispose();
    inlineFocus.dispose();
    transform.dispose();
    super.onClose();
  }
}

class SignaturePainter extends CustomPainter {
  SignaturePainter(this.points);
  final List<Offset?> points;
  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = Colors.black
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
    for (var i = 1; i < points.length; i++) {
      if (points[i - 1] != null && points[i] != null) {
        canvas.drawLine(points[i - 1]!, points[i]!, paint);
      }
    }
  }

  @override
  bool shouldRepaint(SignaturePainter oldDelegate) => true;
}

class EditorBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => EditorController());
  }
}
