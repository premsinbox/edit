import 'dart:io';
import 'dart:ui' as ui;

import 'package:bulk_certificate_editor/core/theme/app_theme.dart';
import 'package:bulk_certificate_editor/data/database/app_database.dart';
import 'package:bulk_certificate_editor/data/repositories/project_repository.dart';
import 'package:bulk_certificate_editor/data/services/certificate_renderer.dart';
import 'package:bulk_certificate_editor/domain/entities/project.dart';
import 'package:bulk_certificate_editor/features/editor/editor_controller.dart';
import 'package:bulk_certificate_editor/features/editor/editor_toolbar.dart';
import 'package:bulk_certificate_editor/features/editor/font_picker.dart';
import 'package:bulk_certificate_editor/features/editor/project_flow_controller.dart';
import 'package:bulk_certificate_editor/routes/app_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;

// Persistence is exercised by the repository tests. Keep delayed SQLite writes
// out of Flutter's fake clock while widget tests exercise the same mutations.
class _WidgetFlowController extends ProjectFlowController {
  @override
  void touched() {
    p.edited = DateTime.now();
    revision.value++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const captureKey = ValueKey('screen-capture');
  late Directory directory;
  late AppDatabase database;
  late ProjectFlowController flow;

  setUpAll(() async {
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await font.load();
  });

  setUp(() async {
    Get.testMode = true;
    directory = await Directory.systemTemp.createTemp('bulk_image_ui_');
    database = AppDatabase.memory();
    final background = img.Image(width: 1200, height: 850);
    img.fill(background, color: img.ColorRgb8(252, 250, 242));
    img.drawRect(
      background,
      x1: 24,
      y1: 24,
      x2: 1176,
      y2: 826,
      color: img.ColorRgb8(0, 128, 105),
      thickness: 9,
    );
    final file = File('${directory.path}/certificate.png');
    await file.writeAsBytes(img.encodePng(background));
    final sample =
        Project(id: 'sample', name: 'Certificate of achievement')
          ..completed = 4
          ..headers = ['Name', 'Course']
          ..rows = [
            Recipient(
              id: 'alice',
              cells: {'Name': 'Alice Morgan', 'Course': 'Design foundations'},
            ),
            Recipient(
              id: 'dev',
              cells: {'Name': 'Dev Kumar', 'Course': 'Creative leadership'},
            ),
          ]
          ..images = [
            BackgroundAsset(
              id: 'background',
              path: file.path,
              width: 1200,
              height: 850,
            ),
          ]
          ..layers = [
            LayerModel(
              id: 'title',
              text: 'CERTIFICATE OF ACHIEVEMENT',
              x: .12,
              y: .16,
              w: .76,
              h: .14,
              size: 42,
              color: 0xff008069,
            ),
            LayerModel(
              id: 'name',
              text: '{Name}',
              x: .16,
              y: .41,
              w: .68,
              h: .14,
              size: 48,
            ),
            LayerModel(
              id: 'course',
              text: 'For successfully completing {Course}',
              x: .13,
              y: .62,
              w: .74,
              h: .1,
              size: 25,
            ),
          ];
    final repository = ProjectRepository(database, directory);
    await repository.save(sample);
    Get.put(repository, permanent: true);
    flow = Get.put<ProjectFlowController>(
      _WidgetFlowController(),
      permanent: true,
    )..open(sample);
  });

  tearDown(() async {
    await flow.flush();
    flow.project.value = null;
    Get.reset();
    await database.close();
    await directory.delete(recursive: true);
  });

  Future<void> open(WidgetTester tester, String route, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.build(false),
        initialRoute: route,
        getPages: AppPages.pages,
        builder: (_, child) => RepaintBoundary(key: captureKey, child: child!),
      ),
    );
    for (var attempt = 0; attempt < 8; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
      if (route == '/editor' &&
          Get.find<EditorController>().images.isNotEmpty) {
        break;
      }
    }
    if (route == '/editor') {
      expect(
        Get.find<EditorController>().images,
        isNotEmpty,
        reason:
            'The certificate background must decode before testing the editor',
      );
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  const sizes = {
    'phone portrait': Size(390, 844),
    'compact landscape': Size(844, 390),
  };
  const screens = {
    '/': 'Bulk Image',
    '/images': 'Images & crop',
    '/data': 'Map your data',
    '/editor': 'Design certificate',
    '/preview': 'Preview certificates',
    '/export': 'Export your images',
  };

  for (final viewport in sizes.entries) {
    for (final screen in screens.entries) {
      testWidgets('${screen.key} renders at ${viewport.key}', (tester) async {
        await open(tester, screen.key, viewport.value);
        if (screen.key == '/') {
          expect(find.text(screen.value), findsOneWidget);
          expect(find.byType(AppBar), findsOneWidget);
        } else {
          expect(find.byType(AppBar), findsNothing);
          expect(
            find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.label == screen.value,
            ),
            findsOneWidget,
          );
        }
      });
    }

    testWidgets('font picker and close tools at ${viewport.key}', (
      tester,
    ) async {
      await open(tester, '/editor', viewport.value);
      final editor = Get.find<EditorController>();
      editor.select(flow.p.layers[1]);
      await tester.pumpAndSettle();
      expect(find.byType(EditToolBar), findsOneWidget);
      expect(find.byTooltip('Close tools'), findsOneWidget);

      await tester.tap(find.text('Font'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('All fonts'));
      await tester.pumpAndSettle();
      expect(find.byType(FontPicker), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.enterText(
        find.widgetWithText(TextField, 'Search fonts'),
        'Lora',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Lora'));
      await tester.pumpAndSettle();
      expect(editor.selectedLayer.value!.font, 'Lora');
      expect(flow.p.layers[1].font, 'Lora');
      Get.back<void>();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close tools'));
      await tester.pumpAndSettle();
      expect(editor.selectedLayer.value, isNull);
      expect(find.byType(DefaultToolBar), findsOneWidget);
      expect(find.text('Next: Preview'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.runAsync(flow.flush);
    });

    testWidgets('data warnings fit at ${viewport.key}', (tester) async {
      flow.p.rows.last.cells['Course'] = '';
      await open(tester, '/data', viewport.value);
      final checks = find.textContaining('data checks');
      await tester.ensureVisible(checks);
      await tester.tap(checks);
      await tester.pumpAndSettle();
      expect(find.text('Empty cells in Course'), findsOneWidget);
      Get.back<void>();
      await tester.pumpAndSettle();
    });

    testWidgets('font search fits above keyboard at ${viewport.key}', (
      tester,
    ) async {
      await open(tester, '/editor', viewport.value);
      Get.find<EditorController>().select(flow.p.layers[1]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Font'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('All fonts'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding(
        bottom: viewport.value.height * .4,
      );
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('undo recalculates the canvas aspect ratio', (tester) async {
    await open(tester, '/editor', const Size(390, 844));
    final canvas = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is CertificatePainter,
    );
    final initialSize = tester.getSize(canvas);
    flow.change(() => flow.p.ratio = 1);
    await tester.pumpAndSettle();
    final squareSize = tester.getSize(canvas);
    expect(squareSize.width / squareSize.height, closeTo(1, .001));
    flow.undo();
    await tester.pumpAndSettle();
    expect(tester.getSize(canvas), initialSize);
    await tester.runAsync(flow.flush);
  });

  testWidgets('one finger moves the selected layer without changing zoom', (
    tester,
  ) async {
    await open(tester, '/editor', const Size(390, 844));
    final editor = Get.find<EditorController>();
    editor.select(flow.p.layers[1]);
    await tester.pumpAndSettle();
    final x = flow.p.layers[1].x;
    final painting = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is CertificatePainter,
    );
    final box = tester.getRect(painting);
    final layer = flow.p.layers[1];
    final center = Offset(
      box.left + (layer.x + layer.w / 2) * box.width,
      box.top + (layer.y + layer.h / 2) * box.height,
    );
    final gesture = await tester.startGesture(center);
    await gesture.moveBy(const Offset(25, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(25, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(flow.p.layers[1].x, greaterThan(x));
    expect(editor.transform.value.getMaxScaleOnAxis(), 1);
  });

  testWidgets('two-finger zoom never changes the selected layer', (
    tester,
  ) async {
    await open(tester, '/editor', const Size(390, 844));
    final editor = Get.find<EditorController>();
    editor.select(flow.p.layers[1]);
    await tester.pumpAndSettle();
    final layer = flow.p.layers[1].copy();
    final painting = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is CertificatePainter,
    );
    final box = tester.getRect(painting);
    final center = Offset(
      box.left + (layer.x + layer.w / 2) * box.width,
      box.top + (layer.y + layer.h / 2) * box.height,
    );
    final first = await tester.createGesture(pointer: 1),
        second = await tester.createGesture(pointer: 2);
    await first.down(center - const Offset(20, 0));
    await second.down(center + const Offset(20, 0));
    await tester.pump();
    await first.moveTo(center - const Offset(50, 0));
    await second.moveTo(center + const Offset(50, 0));
    await tester.pump();
    expect(flow.p.layers[1].x, layer.x);
    expect(flow.p.layers[1].y, layer.y);
    expect(flow.p.layers[1].w, layer.w);
    expect(flow.p.layers[1].h, layer.h);
    expect(editor.transform.value.getMaxScaleOnAxis(), greaterThan(1));
    await first.up();
    await second.up();
    await tester.pumpAndSettle();
  });

  testWidgets('editor screenshot', (tester) async {
    await open(tester, '/editor', const Size(390, 844));
    final outputPath = Platform.environment['BULK_IMAGE_SCREENSHOT'];
    if (outputPath == null) return;
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(captureKey),
      );
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(outputPath).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  });
}
