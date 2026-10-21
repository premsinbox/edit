import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';
import '../../domain/entities/project.dart';
import '../../core/utils/feedback.dart';
import '../../data/services/certificate_renderer.dart';
import 'project_flow_controller.dart';

class EditorController extends GetxController {
  final flow = Get.find<ProjectFlowController>();
  final selectedLayer = Rxn<LayerModel>();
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
      row: flow.recipient,
      index: flow.page.value,
      master: !flow.pageOnly.value,
    );
    if (request == _imageRequest && !isClosed) {
      images.assignAll(loaded);
    }
  }

  void select(LayerModel? l) {
    loadImages();
    selectedLayer.value = l?.copy();
  }

  void refreshSelected() {
    loadImages();
    final id = selectedLayer.value?.id;
    selectedLayer.value =
        flow.visibleLayers.where((e) => e.id == id).firstOrNull?.copy();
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
    flow.saveLayer(layer, history: history);
    selectedLayer.value = layer;
  }

  void addText([String text = 'Your text']) {
    final l = LayerModel(id: newId(), text: text);
    flow.saveLayer(l);
    select(l);
  }

  Future<void> addImage({bool replace = false}) async {
    try {
      final file = await FilePicker.platform.pickFiles(type: FileType.image);
      if (file?.files.single.path == null) {
        return;
      }
      final path = await flow.repository.importAsset(file!.files.single.path!);
      if (replace) {
        edit((l) => l.path = path);
      } else {
        final l = LayerModel(
          id: newId(),
          type: 'image',
          path: path,
          w: .3,
          h: .3,
          x: .35,
          y: .35,
        );
        flow.saveLayer(l);
        select(l);
      }
      await loadImages();
    } catch (e) {
      notice('Could not add artwork: $e');
    }
  }

  void addQr() {
    final l = LayerModel(
      id: newId(),
      type: 'qr',
      text: flow.p.headers.isEmpty ? '{project}' : '{${flow.p.headers.first}}',
      w: .2,
      h: .2 * flow.p.ratio,
      x: .4,
    );
    flow.saveLayer(l);
    select(l);
  }

  Future<void> shape() async {
    final type = await Get.dialog<String>(
      SimpleDialog(
        title: const Text('Add shape'),
        children: [
          for (final s in ['rectangle', 'circle', 'line'])
            SimpleDialogOption(
              onPressed: () => Get.back(result: s),
              child: Text(s),
            ),
        ],
      ),
    );
    if (type == null) {
      return;
    }
    final l = LayerModel(
      id: newId(),
      type: 'shape',
      text: type,
      w: .3,
      h: .15,
      color: 0xff008069,
      size: 3,
    );
    flow.saveLayer(l);
    select(l);
  }

  void move(Offset delta, Size size) {
    edit((l) {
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
    }, history: false);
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
      list.removeAt(i);
      list.insert(j, l.copy());
    });
  }

  void setZoom(double z) {
    zoom.value = z;
    transform.value = Matrix4.identity()..scaleByDouble(z, z, z, 1);
  }

  Future<void> signature({bool replace = false}) async {
    final points = <Offset?>[];
    var drawingSize = const Size(500, 240);
    final result = await Get.dialog<bool>(
      StatefulBuilder(
        builder:
            (context, set) => AlertDialog(
              title: const Text('Draw your signature'),
              content: SizedBox(
                width: 500,
                height: 240,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    drawingSize = Size(
                      constraints.maxWidth,
                      constraints.maxHeight,
                    );
                    return GestureDetector(
                      onPanStart: (d) => set(() => points.add(d.localPosition)),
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
              actions: [
                TextButton(
                  onPressed: () => set(points.clear),
                  child: const Text('Clear'),
                ),
                TextButton(
                  onPressed: () => Get.back(result: false),
                  child: const Text('Cancel'),
                ),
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
      ),
    );
    if (result != true) {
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
    if (replace) {
      edit((l) => l.path = file.path);
    } else {
      final l = LayerModel(
        id: newId(),
        type: 'signature',
        path: file.path,
        w: .35,
        h: .16,
      );
      flow.saveLayer(l);
      select(l);
    }
    await loadImages();
  }

  @override
  void onClose() {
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
