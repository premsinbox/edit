import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:bulk_certificate_editor/core/theme/app_theme.dart';
import 'package:bulk_certificate_editor/domain/entities/project.dart';
import 'package:bulk_certificate_editor/domain/entities/element_geometry.dart';
import 'package:bulk_certificate_editor/data/database/app_database.dart';
import 'package:bulk_certificate_editor/data/repositories/project_repository.dart';
import 'package:bulk_certificate_editor/data/services/export_service.dart';
import 'package:bulk_certificate_editor/features/editor/editor_controller.dart';
import 'package:bulk_certificate_editor/features/editor/editor_view.dart';
import 'package:bulk_certificate_editor/features/editor/project_flow_controller.dart';
import 'package:bulk_certificate_editor/features/editor/selection_overlay.dart';

class TestFlow extends ProjectFlowController {
  @override
  void touched() {
    p.edited = DateTime.now();
    revision.value++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late AppDatabase database;
  late ProjectFlowController flow;
  late EditorController editor;
  late String artwork;
  const captureKey = ValueKey('capture');
  setUpAll(() async {
    await (FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
  });
  setUp(() async {
    Get.testMode = true;
    directory = await Directory.systemTemp.createTemp('universal-selection-');
    database = AppDatabase.memory();
    final background = img.Image(width: 600, height: 400);
    img.fill(background, color: img.ColorRgb8(255, 255, 255));
    final bg = File('${directory.path}/background.png');
    await bg.writeAsBytes(img.encodePng(background));
    final source = img.Image(width: 400, height: 200);
    img.fill(source, color: img.ColorRgb8(220, 30, 30));
    img.fillRect(
      source,
      x1: 200,
      y1: 0,
      x2: 399,
      y2: 199,
      color: img.ColorRgb8(30, 180, 50),
    );
    artwork = '${directory.path}/artwork.png';
    await File(artwork).writeAsBytes(img.encodePng(source));
    final project =
        Project(id: 'p', name: 'Selection project')
          ..ratio = 1.5
          ..step = 2
          ..completed = 4
          ..images = [
            BackgroundAsset(id: 'bg', path: bg.path, width: 600, height: 400),
          ]
          ..headers = ['Name']
          ..rows = [
            Recipient(id: 'ada', cells: {'Name': 'Ada'}),
            Recipient(id: 'grace', cells: {'Name': 'Grace'}),
          ]
          ..layers = [
            LayerModel(
              id: 'element',
              type: 'image',
              path: artwork,
              x: .25,
              y: .3,
              w: .5,
              h: .32,
            ),
          ];
    Get.put(ProjectRepository(database, directory));
    flow = Get.put<ProjectFlowController>(TestFlow())..open(project);
    editor = Get.put(EditorController());
    await editor.loadImages();
  });
  tearDown(() async {
    editor.cancelCrop();
    editor.endTransform();
    Get.delete<EditorController>(force: true);
    flow.project.value = null;
    Get.reset();
    await database.close();
    await directory.delete(recursive: true);
  });
  Future<void> open(
    WidgetTester tester, {
    Size viewport = const Size(390, 844),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = viewport;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.build(false),
        home: const EditorView(),
        builder: (_, child) => RepaintBoundary(key: captureKey, child: child!),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Finder handle(ElementHandle h) => find.byKey(ValueKey('resize-${h.name}'));
  Future<void> drag(WidgetTester tester, Finder finder, Offset delta) async {
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await gesture.moveBy(delta / 2);
    await tester.pump();
    await gesture.moveBy(delta / 2);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  for (final type in [
    'text',
    'image',
    'frame',
    'sticker',
    'icon',
    'shape',
    'qr',
    'signature',
    'overlay',
    'template',
  ]) {
    testWidgets(
      '$type uses exactly the same eight controls and fixed toolbar',
      (tester) async {
        flow.p.layers.single.type = type;
        editor.select(flow.p.layers.single);
        await open(tester);
        expect(find.byType(ElementSelectionOverlay), findsOneWidget);
        for (final h in ElementHandle.values) {
          expect(handle(h), findsOneWidget);
          expect(tester.getSize(handle(h)), const Size(44, 44));
        }
        expect(find.byKey(const ValueKey('rotation-handle')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('floating-element-toolbar')),
          findsOneWidget,
        );
        expect(find.byTooltip('Lock element'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final h in ElementHandle.values) {
    testWidgets('${h.name} drags continuously on a rotated and zoomed element', (
      tester,
    ) async {
      final layer =
          flow.p.layers.single
            ..type = 'shape'
            ..preserveAspect = false
            ..angle = .35;
      editor.select(layer);
      await open(tester);
      // Zoom around the center of the selection, keeping all controls on screen.
      final center = tester.getCenter(
        find.byKey(const ValueKey('canvas-artwork')),
      );
      final size = tester.getSize(find.byKey(const ValueKey('canvas-artwork')));
      editor.transform.value =
          Matrix4.identity()
            ..scaleByDouble(1.25, 1.25, 1.25, 1)
            ..setTranslationRaw(-390 * .125, -(size.height + 96) * .125, 0);
      await tester.pumpAndSettle();
      final before = flow.p.layers.single.copy();
      final gestureDelta = ElementGeometry.rotate(
        Offset(h.dx * 22.0, h.dy * 18.0),
        before.angle,
      );
      await drag(tester, handle(h), gestureDelta);
      final after = flow.p.layers.single;
      expect(after.id, before.id);
      if (h.dx == 0) {
        expect(after.w, closeTo(before.w, 1e-7));
      } else {
        expect(after.w, greaterThan(before.w));
      }
      if (h.dy == 0) {
        expect(after.h, closeTo(before.h, 1e-7));
      } else {
        expect(after.h, greaterThan(before.h));
      }
      flow.undo();
      editor.refreshSelected();
      await tester.pumpAndSettle();
      expect(flow.p.layers.single.toJson(), before.toJson());
      flow.redo();
      editor.refreshSelected();
      await tester.pumpAndSettle();
      expect(flow.p.layers.single.toJson(), after.toJson());
      expect(center.dx, isPositive);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('controls stay screen-sized and aligned after zoom and pan', (
    tester,
  ) async {
    editor.select(flow.p.layers.single);
    await open(tester);
    final before = editor.selectedLayer.value!.toJson();
    final old = tester.getCenter(handle(ElementHandle.topLeft));
    editor.transform.value =
        Matrix4.identity()
          ..scaleByDouble(1.3, 1.3, 1.3, 1)
          ..setTranslationRaw(-40, -50, 0);
    await tester.pumpAndSettle();
    expect(tester.getSize(handle(ElementHandle.topLeft)), const Size(44, 44));
    expect(tester.getCenter(handle(ElementHandle.topLeft)), isNot(old));
    expect(editor.selectedLayer.value!.toJson(), before);
    final corners =
        ElementHandle.values.map((h) => tester.getCenter(handle(h))).toList();
    expect(
      (corners[1] - corners[0]).distance,
      closeTo((corners[2] - corners[1]).distance, 1e-6),
    );
  });
  testWidgets(
    'rotation control moves around the center and can reset from More',
    (tester) async {
      editor.select(flow.p.layers.single);
      await open(tester);
      final before = flow.p.layers.single.copy();
      final top = tester.getCenter(handle(ElementHandle.top)),
          bottom = tester.getCenter(handle(ElementHandle.bottom)),
          center = (top + bottom) / 2;
      final rotation = tester.getCenter(
        find.byKey(const ValueKey('rotation-handle')),
      );
      final gesture = await tester.startGesture(rotation);
      await gesture.moveTo(
        center + ElementGeometry.rotate(rotation - center, .4),
      );
      await tester.pump();
      await gesture.moveTo(
        center + ElementGeometry.rotate(rotation - center, .8),
      );
      await gesture.up();
      await tester.pumpAndSettle();
      final after = flow.p.layers.single;
      expect(after.angle, closeTo(math.pi / 4, .06));
      expect(after.x, before.x);
      expect(after.y, before.y);
      expect(after.w, before.w);
      expect(after.h, before.h);
      await tester.tap(find.byTooltip('More element options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset rotation'));
      await tester.pumpAndSettle();
      expect(flow.p.layers.single.angle, 0);
    },
  );
  testWidgets(
    'element actions select duplicates, lock and delete without dragging',
    (tester) async {
      editor.select(flow.p.layers.single);
      await open(tester);
      final initial = flow.p.layers.single.toJson();
      await tester.ensureVisible(find.byTooltip('Lock element'));
      await tester.tap(find.byTooltip('Lock element'));
      await tester.pumpAndSettle();
      expect(flow.p.layers.single.locked, isTrue);
      final locked = flow.p.layers.single.toJson();
      expect(handle(ElementHandle.bottomRight), findsNothing);
      expect(find.byTooltip('Delete element'), findsNothing);
      expect(flow.p.layers.single.toJson(), locked);
      await tester.ensureVisible(find.byTooltip('Unlock element'));
      await tester.tap(find.byTooltip('Unlock element'));
      await tester.pumpAndSettle();
      expect(flow.p.layers.single.toJson(), initial);
      await tester.tap(find.byTooltip('Duplicate element'));
      await tester.pumpAndSettle();
      expect(flow.p.layers, hasLength(2));
      expect(editor.selectedLayer.value!.id, isNot(initial['id']));
      await tester.ensureVisible(find.byTooltip('Delete element'));
      await tester.tap(find.byTooltip('Delete element'));
      await tester.pumpAndSettle();
      expect(flow.p.layers, hasLength(1));
      expect(editor.selectedLayer.value, isNull);
      expect(flow.p.layers.single.toJson(), initial);
    },
  );
  testWidgets('crop is a cancellable draft with one isolated undo action', (
    tester,
  ) async {
    flow.pageOnly.value = true;
    editor.select(flow.visibleLayers.single);
    await open(tester);
    final original = flow.p.layers.single.toJson();
    final source = await tester.runAsync(() => File(artwork).readAsBytes());
    await tester.tap(find.text('Crop'));
    await tester.pumpAndSettle();
    expect(editor.cropDraft.value, isNotNull);
    expect(find.text('Apply'), findsOneWidget);
    editor.setCropZoom(2);
    await tester.pumpAndSettle();
    final preview = editor.cropDraft.value!;
    expect(preview.w, original['w']);
    expect(preview.h, original['h']);
    expect(preview.crop[2], lessThan(1));
    expect(flow.p.overrides, isEmpty);
    await tester.tap(find.byKey(const ValueKey('cancel-crop')));
    await tester.pumpAndSettle();
    expect(flow.p.layers.single.toJson(), original);
    expect(flow.p.overrides, isEmpty);
    await tester.tap(find.text('Crop'));
    await tester.pumpAndSettle();
    editor.setCropZoom(3);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('apply-crop')));
    await tester.pumpAndSettle();
    expect(flow.p.layersFor('ada').single.crop[2], lessThan(1));
    expect(flow.p.layersFor('grace').single.toJson(), original);
    expect(await tester.runAsync(() => File(artwork).readAsBytes()), source);
    flow.undo();
    editor.refreshSelected();
    await tester.pumpAndSettle();
    expect(flow.p.overrides, isEmpty);
    flow.redo();
    editor.refreshSelected();
    await tester.pumpAndSettle();
    expect(flow.p.layersFor('ada').single.crop[2], lessThan(1));
    await tester.runAsync(() async {
      await flow.repository.save(flow.p);
      final loaded = (await flow.repository.all()).single;
      expect(
        loaded.layersFor('ada').single.crop,
        flow.p.layersFor('ada').single.crop,
      );
    });
  });
  testWidgets('exported PNG and PDF exclude all selection controls', (
    tester,
  ) async {
    editor.select(flow.p.layers.single);
    await open(tester);
    expect(find.byType(ElementSelectionOverlay), findsOneWidget);
    await tester.runAsync(() async {
      final png = await ExportService().run(
        flow.p,
        [flow.p.rows.first],
        ExportSettings()..zip = false,
        directory,
        (_, __) {},
      );
      expect(png.failed, isEmpty);
      final image = img.decodePng(await File(png.files.single).readAsBytes())!;
      expect(
        image.any((pixel) => pixel.r == 139 && pixel.g == 61 && pixel.b == 255),
        isFalse,
      );
      final pdf = await ExportService().run(
        flow.p,
        [flow.p.rows.first],
        ExportSettings()
          ..format = 'pdf'
          ..zip = false,
        directory,
        (_, __) {},
      );
      expect(pdf.failed, isEmpty);
      expect(
        String.fromCharCodes(
          (await File(pdf.files.single).readAsBytes()).take(5),
        ),
        '%PDF-',
      );
    });
  });
  for (final ratio in [1.0, .8, 9 / 16, 16 / 9]) {
    testWidgets('selection and page isolation on $ratio canvases', (
      tester,
    ) async {
      flow.p.ratio = ratio;
      flow.pageOnly.value = true;
      editor.select(flow.visibleLayers.single);
      await open(tester);
      final before = flow.p.layers.single.toJson();
      await drag(tester, handle(ElementHandle.right), const Offset(24, 0));
      expect(
        flow.p.layersFor('ada').single.w,
        greaterThan(before['w'] as double),
      );
      expect(flow.p.layersFor('grace').single.toJson(), before);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('small body drags escape center snapping without sticking', (
    tester,
  ) async {
    editor.select(flow.p.layers.single);
    await open(tester);
    final box = tester.getRect(find.byKey(const ValueKey('canvas-artwork')));
    final l = flow.p.layers.single;
    final center = Offset(
      box.left + (l.x + l.w / 2) * box.width,
      box.top + (l.y + l.h / 2) * box.height,
    );
    final x = l.x;
    final gesture = await tester.startGesture(center);
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    for (var n = 0; n < 12; n++) {
      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(flow.p.layers.single.x, greaterThan(x + .03));
  });
  testWidgets(
    'crop body drag changes source position without moving frame or canvas',
    (tester) async {
      editor.select(flow.p.layers.single);
      await open(tester);
      await tester.tap(find.text('Crop'));
      await tester.pumpAndSettle();
      editor.setCropZoom(3);
      await tester.pumpAndSettle();
      final before = editor.cropDraft.value!.copy();
      final transform = editor.transform.value.clone();
      final box = tester.getRect(find.byKey(const ValueKey('canvas-artwork')));
      final center = Offset(
        box.left + (before.x + before.w / 2) * box.width,
        box.top + (before.y + before.h / 2) * box.height,
      );
      final gesture = await tester.startGesture(center);
      await gesture.moveBy(const Offset(25, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(25, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      final after = editor.cropDraft.value!;
      expect(after.crop[0], lessThan(before.crop[0]));
      expect(after.x, before.x);
      expect(after.y, before.y);
      expect(after.w, before.w);
      expect(after.h, before.h);
      expect(editor.transform.value, transform);
      expect(flow.p.layers.single.crop, [0, 0, 1, 1]);
      editor.cancelCrop();
      await tester.pumpAndSettle();
    },
  );
  testWidgets('selected artwork screenshot', (tester) async {
    flow.p.layers.single.angle = .18;
    editor.select(flow.p.layers.single);
    await open(tester);
    final output = Platform.environment['BULK_SELECTION_SCREENSHOT'];
    if (output == null) {
      return;
    }
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(captureKey),
      );
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(output).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  });
}
