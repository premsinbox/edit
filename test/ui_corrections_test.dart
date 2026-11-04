import 'package:bulk_certificate_editor/core/widgets/bento_widgets.dart';
import 'dart:io';
import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:bulk_certificate_editor/core/theme/app_theme.dart';
import 'package:bulk_certificate_editor/core/utils/font_catalog.dart';
import 'package:bulk_certificate_editor/core/utils/text_layout.dart';
import 'package:bulk_certificate_editor/core/utils/output_names.dart';
import 'package:bulk_certificate_editor/core/widgets/system_theme.dart';
import 'package:bulk_certificate_editor/data/services/download_service.dart';
import 'package:bulk_certificate_editor/data/services/export_share_service.dart';
import 'package:bulk_certificate_editor/data/services/export_service.dart';
import 'package:bulk_certificate_editor/features/export/export_controller.dart';
import 'package:bulk_certificate_editor/core/widgets/flow_scaffold.dart';
import 'package:bulk_certificate_editor/core/widgets/option_pill.dart';
import 'package:bulk_certificate_editor/data/database/app_database.dart';
import 'package:bulk_certificate_editor/data/repositories/project_repository.dart';
import 'package:bulk_certificate_editor/data/services/app_settings.dart';
import 'package:bulk_certificate_editor/domain/entities/project.dart';
import 'package:bulk_certificate_editor/domain/entities/element_geometry.dart';
import 'package:bulk_certificate_editor/features/crop/crop_controller.dart';
import 'package:bulk_certificate_editor/features/dashboard/dashboard_controller.dart';
import 'package:bulk_certificate_editor/features/data_sheet/data_sheet_controller.dart';
import 'package:bulk_certificate_editor/features/editor/editor_controller.dart';
import 'package:bulk_certificate_editor/features/editor/project_flow_controller.dart';
import 'package:bulk_certificate_editor/features/editor/text_tools.dart';
import 'package:bulk_certificate_editor/routes/app_pages.dart';
import 'package:bulk_certificate_editor/features/data_sheet/spreadsheet_import_sheet.dart';
import 'package:bulk_certificate_editor/features/export/export_view.dart';
import 'package:bulk_certificate_editor/core/widgets/app_sheet.dart';
import 'package:bulk_certificate_editor/data/services/spreadsheet_service.dart';

class MemoryFlow extends ProjectFlowController {
  @override
  void touched() {
    p.edited = DateTime.now();
    revision.value++;
  }
}

class DeferredSharing extends ExportShareService {
  final opened = Completer<void>();
  int calls = 0;
  ExportShareTarget? chosen;
  @override
  Future<List<ExportShareTarget>> targets(List<String> paths) async => const [
    ExportShareTarget(id: 'com.whatsapp', label: 'WhatsApp'),
    ExportShareTarget(id: 'com.google.android.gm', label: 'Gmail'),
  ];
  @override
  Future<void> share(
    List<String> paths, {
    ExportShareTarget? target,
    Rect? origin,
  }) async {
    calls++;
    chosen = target;
    await opened.future;
  }
}

class DeferredTargets extends ExportShareService {
  final pending = Completer<List<ExportShareTarget>>();
  @override
  Future<List<ExportShareTarget>> targets(List<String> paths) => pending.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late AppDatabase database;
  late ProjectFlowController flow;
  late AppSettings settings;
  const capture = ValueKey('capture-corrections');

  setUpAll(() async {
    for (final name in FontCatalog.bundled) {
      await (FontLoader(name)
        ..addFont(rootBundle.load('assets/fonts/$name.ttf'))).load();
    }
  });
  setUp(() async {
    Get.testMode = true;
    root = await Directory.systemTemp.createTemp('bulk-corrections-');
    database = AppDatabase.memory();
    final image = img.Image(width: 1200, height: 850);
    img.fill(image, color: img.ColorRgb8(253, 251, 244));
    img.drawRect(
      image,
      x1: 30,
      y1: 30,
      x2: 1170,
      y2: 820,
      color: img.ColorRgb8(0, 128, 105),
      thickness: 8,
    );
    final path = '${root.path}/design.png';
    await File(path).writeAsBytes(img.encodePng(image));
    final portraitPath = '${root.path}/portrait.png';
    await File(
      portraitPath,
    ).writeAsBytes(img.encodePng(img.copyRotate(image, angle: 90)));
    final p =
        Project(id: 'p', name: 'Achievement certificates')
          ..step = 2
          ..completed = 4
          ..ratio = 1200 / 850
          ..images = [
            BackgroundAsset(id: 'one', path: path, width: 1200, height: 850),
            BackgroundAsset(
              id: 'two',
              path: portraitPath,
              width: 850,
              height: 1200,
            ),
          ]
          ..headers = ['Name', 'Course']
          ..rows = [
            Recipient(
              id: 'ada',
              cells: {'Name': 'Ada Lovelace', 'Course': 'Creative design'},
            ),
            Recipient(
              id: 'grace',
              cells: {'Name': 'Grace Hopper', 'Course': 'Creative design'},
            ),
          ]
          ..layers = [
            LayerModel(
              id: 'title',
              text: 'CERTIFICATE OF ACHIEVEMENT',
              size: 42,
              bold: true,
              color: 0xff008069,
              y: .2,
            ),
            LayerModel(
              id: 'name',
              text: '{Name}',
              size: 64,
              bold: true,
              y: .42,
              h: .18,
            ),
            LayerModel(
              id: 'course',
              text: 'For completing {Course}',
              size: 30,
              y: .65,
            ),
          ];
    final repo = Get.put(ProjectRepository(database, root));
    await repo.save(p);
    settings = Get.put(AppSettings(root));
    flow = Get.put<ProjectFlowController>(MemoryFlow())..open(p);
  });
  tearDown(() async {
    flow.project.value = null;
    Get.reset();
    await database.close();
    if (await root.exists()) await root.delete(recursive: true);
  });
  Future<void> open(
    WidgetTester tester,
    String route, {
    Size size = const Size(390, 844),
    bool dark = false,
    double textScale = 1,
  }) async {
    final step = [
      '/images',
      '/data',
      '/editor',
      '/preview',
      '/export',
    ].indexOf(route);
    if (step >= 0) flow.p.step = step;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (route == '/images') {
      await tester.runAsync(() async {
        for (final asset in flow.p.images) {
          for (final width in [160, 3000]) {
            final stream = ResizeImage(
              FileImage(File(asset.path)),
              width: width,
            ).resolve(ImageConfiguration.empty);
            final ready = Completer<void>();
            final listener = ImageStreamListener(
              (_, __) {
                if (!ready.isCompleted) ready.complete();
              },
              onError: (Object e, StackTrace? stack) {
                if (!ready.isCompleted) ready.completeError(e, stack);
              },
            );
            stream.addListener(listener);
            await ready.future;
            stream.removeListener(listener);
          }
        }
      });
    }
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.build(false),
        darkTheme: AppTheme.build(true),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        initialRoute: route,
        getPages: AppPages.pages,
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: RepaintBoundary(key: capture, child: child!),
            ),
      ),
    );
    for (var attempt = 0; attempt < 10; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
      if (!Get.isRegistered<EditorController>() ||
          Get.find<EditorController>().images.isNotEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  Future<void> screenshot(WidgetTester tester, String name) async {
    final folder = Platform.environment['BULK_CORRECTIONS_SCREENSHOTS'];
    if (folder == null) return;
    for (var frame = 0; frame < 4; frame++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    await tester.runAsync(() async {
      await Directory(folder).create(recursive: true);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(capture),
      );
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$folder/$name.png').writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> closeSheet(WidgetTester tester) async {
    Get.back<void>();
    await tester.pumpAndSettle();
  }

  for (final route in [
    '/',
    '/images',
    '/data',
    '/editor',
    '/preview',
    '/export',
    '/settings',
  ]) {
    for (final landscape in [false, true]) {
      testWidgets(
        '$route remains usable in dark ${landscape ? 'landscape' : 'portrait'}',
        (tester) async {
          await open(
            tester,
            route,
            dark: true,
            size: landscape ? const Size(844, 390) : const Size(390, 844),
          );
          expect(tester.takeException(), isNull);
          await screenshot(
            tester,
            'screen-${route == '/' ? 'dashboard' : route.substring(1)}-dark-${landscape ? 'landscape' : 'portrait'}',
          );
        },
      );
    }
    testWidgets('$route supports larger system text', (tester) async {
      await open(tester, route, textScale: 1.3);
      expect(tester.takeException(), isNull);
      await screenshot(
        tester,
        'screen-${route == '/' ? 'dashboard' : route.substring(1)}-light',
      );
    });
  }

  test(
    'settings survive restart and queued writes retain latest choice',
    () async {
      settings.mode.value = ThemeMode.dark;
      final first = settings.save();
      settings.exportPath.value = '${root.path}/exports';
      settings.highQuality.value = false;
      await settings.save();
      await first;
      final loaded = await AppSettings(root).load();
      expect(loaded.mode.value, ThemeMode.dark);
      expect(loaded.exportPath.value, '${root.path}/exports');
      expect(loaded.highQuality.value, false);
      await settings.file.writeAsString('{broken');
      expect((await AppSettings(root).load()).mode.value, ThemeMode.system);
    },
  );
  test(
    'duplicate project names are unique without removing projects',
    () async {
      final repo = Get.find<ProjectRepository>();
      await repo.save(Project(id: 'duplicate', name: flow.p.name));
      await repo.save(Project(id: 'case', name: flow.p.name.toUpperCase()));
      final dashboard = Get.put(DashboardController());
      await dashboard.refreshProjects();
      final all = await repo.all();
      expect(all, hasLength(3));
      expect(all.map((p) => p.name.toLowerCase()).toSet(), hasLength(3));
      expect(
        uniqueProjectName('  My   design ', ['my design', 'My design (2)']),
        'My design (3)',
      );
    },
  );
  test(
    'crop ratios persist and constrain every handle for mixed image sizes',
    () {
      final c = Get.put(CropController());
      for (final label in [
        'Original',
        '16:9',
        '4:3',
        '1:1',
        '4:5',
        '9:16',
        'Landscape',
        'Portrait',
      ]) {
        c.setRatio(label);
        final target = c.fixedRatio!;
        for (final handle in ElementHandle.values) {
          final rect = c.resize(
            c.image!.crop,
            handle,
            Offset(handle.dx * -32, handle.dy * -20),
            const Size(600, 425),
          );
          expect(
            rect[2] * c.image!.width / (rect[3] * c.image!.height),
            closeTo(target, 1e-7),
            reason: '$label / ${handle.name}',
          );
          expect(rect[0], greaterThanOrEqualTo(0));
          expect(rect[1], greaterThanOrEqualTo(0));
          expect(rect[0] + rect[2], lessThanOrEqualTo(1.0000001));
          expect(rect[1] + rect[3], lessThanOrEqualTo(1.0000001));
        }
        if (label != 'Original') {
          for (final asset in flow.p.images) {
            expect(
              asset.crop[2] * asset.width / (asset.crop[3] * asset.height),
              closeTo(target, 1e-7),
            );
          }
        }
        c.selectImage(1);
        expect(c.ratio.value, label);
        c.selectImage(0);
      }
      c.setRatio('Custom');
      final before = c.image!.crop;
      final free = c.resize(
        before,
        ElementHandle.right,
        const Offset(30, 0),
        const Size(600, 425),
      );
      expect(free[3], closeTo(before[3], 1e-7));
      expect(Project.fromJson(flow.p.toJson()).images.first.cropMode, 'Custom');
    },
  );
  testWidgets(
    'reorder keeps current image and deletion is selective and undoable',
    (tester) async {
      await open(tester, '/images');
      final c = Get.find<CropController>();
      final id = c.image!.id;
      c.reorder(0, 2);
      await tester.pumpAndSettle();
      expect(flow.p.images.map((i) => i.id), ['two', 'one']);
      expect(c.image!.id, id);
      c.selecting.value = true;
      c.selectImage(0);
      c.removeSelected();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      await tester.tap(find.text('Remove images'));
      await tester.pumpAndSettle();
      expect(flow.p.images.single.id, 'one');
      flow.undo();
      await tester.pumpAndSettle();
      expect(flow.p.images, hasLength(2));
      await screenshot(tester, 'images');
    },
  );
  testWidgets(
    'data clear and blank restart reset selection and keep master design',
    (tester) async {
      await open(tester, '/data');
      final c = Get.find<DataSheetController>();
      final pills =
          tester.widgetList<OptionPill>(find.byType(OptionPill)).toList();
      expect(pills.singleWhere((p) => p.selected).label, 'Name');
      c.activeColumn.value = 'Course';
      c.clearData();
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Clear data'));
      await tester.pumpAndSettle();
      expect(flow.p.rows, isEmpty);
      expect(flow.p.overrides, isEmpty);
      expect(flow.p.layers, hasLength(3));
      expect(c.activeColumn.value, '');
      c.row();
      await tester.pumpAndSettle();
      expect(c.activeColumn.value, 'Name');
      expect(flow.p.rows.single.cells, {'Name': ''});
      c.mapColumn('Name');
      expect(flow.p.layers.where((l) => l.text == '{Name}'), hasLength(1));
      c.deleteRow(flow.p.rows.single);
      await tester.pumpAndSettle();
      expect(flow.p.rows, isEmpty);
      flow.undo();
      await tester.pumpAndSettle();
      expect(flow.p.rows, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'column rename preserves template binding and data, including overrides',
    (tester) async {
      await open(tester, '/data');
      final c = Get.find<DataSheetController>();
      flow.p.overrides['ada'] = {
        'name': {'text': 'Welcome {Name|upper}'},
      };
      c.manageColumn('Name');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename column'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Recipient');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(flow.p.headers.first, 'Recipient');
      expect(flow.p.rows.first.cells['Recipient'], 'Ada Lovelace');
      expect(flow.p.layers[1].text, '{Recipient}');
      expect(flow.p.layersFor('ada')[1].text, 'Welcome {Recipient|upper}');
    },
  );
  for (final viewport in [const Size(390, 844), const Size(844, 390)]) {
    testWidgets('on-canvas Excel editing and keyboard tools fit $viewport', (
      tester,
    ) async {
      await open(tester, '/editor', size: viewport);
      final c = Get.find<EditorController>();
      final originalTransform = c.transform.value.clone();
      final box = tester.getRect(find.byKey(const ValueKey('canvas-artwork')));
      final layer = flow.p.layers[1];
      await tester.tapAt(
        Offset(
          box.left + (layer.x + layer.w / 2) * box.width,
          box.top + (layer.y + layer.h / 2) * box.height,
        ),
      );
      // The workspace also recognizes double-tap-to-fit.
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(c.selectedLayer.value?.id, 'name');
      expect(find.byKey(const ValueKey('resize-bottomRight')), findsOneWidget);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(c.inlineText.text, 'Ada Lovelace');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(const ValueKey('inline-canvas-text')), findsOneWidget);
      final beforeTransform = c.transform.value.clone();
      tester.view.viewInsets = FakeViewPadding(bottom: viewport.height * .38);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(InlineTextToolBar)).bottom,
        lessThanOrEqualTo(viewport.height * .62 + 1),
      );
      await tester.enterText(
        find.byKey(const ValueKey('inline-canvas-text')),
        'Ada Byron',
      );
      await tester.pumpAndSettle();
      expect(flow.p.rows.first.cells['Name'], 'Ada Byron');
      expect(flow.p.rows.last.cells['Name'], 'Grace Hopper');
      expect(flow.p.layers[1].text, '{Name}');
      expect(c.transform.value.getMaxScaleOnAxis(), greaterThanOrEqualTo(1));
      await screenshot(
        tester,
        viewport.width < 400 ? 'inline-keyboard' : 'inline-landscape',
      );
      await tester.tap(find.byTooltip('Finish text editing'));
      await tester.pumpAndSettle();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(c.transform.value, originalTransform);
      flow.undo();
      c.refreshSelected();
      await tester.pumpAndSettle();
      expect(flow.p.rows.first.cells['Name'], 'Ada Lovelace');
      expect(beforeTransform.getMaxScaleOnAxis(), greaterThanOrEqualTo(1));
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'plain text is bold by default and mixed templates edit this page only',
    (tester) async {
      await open(tester, '/editor');
      final c = Get.find<EditorController>();
      c.addText();
      await tester.pumpAndSettle();
      expect(c.selectedLayer.value!.bold, isTrue);
      expect(c.selectedLayer.value!.size, 64);
      await tester.enterText(
        find.byKey(const ValueKey('inline-canvas-text')),
        'Congratulations',
      );
      await tester.pumpAndSettle();
      expect(flow.p.layers.last.text, 'Congratulations');
      c.select(flow.p.layers[2]);
      c.beginTextEdit();
      await tester.pumpAndSettle();
      expect(c.inlineText.text, 'For completing Creative design');
      await tester.enterText(
        find.byKey(const ValueKey('inline-canvas-text')),
        'Well done, Ada',
      );
      await tester.pumpAndSettle();
      c.endTextEdit();
      await tester.pumpAndSettle();
      expect(flow.pageOnly.value, isTrue);
      expect(flow.p.layersFor('ada')[2].text, 'Well done, Ada');
      expect(flow.p.layersFor('grace')[2].text, 'For completing {Course}');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'format, quick fonts and hex color changes stay live in dark theme',
    (tester) async {
      await open(tester, '/editor', dark: true);
      final c = Get.find<EditorController>();
      c.select(flow.p.layers[1]);
      c.showPanel('font');
      await tester.pumpAndSettle();
      expect(find.byTooltip('All fonts'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Poppins'));
      await tester.pumpAndSettle();
      expect(flow.p.layers[1].font, 'Poppins');
      c.showPanel('format');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Italic'));
      await tester.tap(find.byTooltip('Underline'));
      await tester.tap(find.byTooltip('Strikethrough'));
      await tester.tap(find.text('ABC'));
      await tester.tap(find.byTooltip('Align justify'));
      await tester.pumpAndSettle();
      final l = flow.p.layers[1];
      expect(l.italic && l.underline && l.strike, isTrue);
      expect(l.align, 'justify');
      expect(l.textCase, 'upper');
      expect(c.textPanel.value, 'format');
      await screenshot(tester, 'format-dark');
      await tester.tap(find.byTooltip('Hide format'));
      await tester.pumpAndSettle();
      expect(c.textPanel.value, '');
      c.showPanel('color');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More colors'));
      await tester.pumpAndSettle();
      final hex = find.byKey(const ValueKey('hex-color-input'));
      await tester.ensureVisible(hex);
      await tester.enterText(hex, '#123ABC');
      await tester.pumpAndSettle();
      expect(c.selectedLayer.value!.color, 0xff123abc);
      expect(flow.p.layers[1].color, 0xff123abc);
      await screenshot(tester, 'color-dark');
      await closeSheet(tester);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('settings switch theme and show storage without an app bar', (
    tester,
  ) async {
    await open(tester, '/settings');
    expect(find.byType(AppBar), findsNothing);
    expect(find.text('Project storage'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    }
    expect(settings.mode.value, ThemeMode.dark);
    expect(Get.theme.brightness, Brightness.dark);
    await screenshot(tester, 'settings-dark');
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    }
    expect(Get.theme.brightness, Brightness.light);
    await screenshot(tester, 'settings-light');
  });
  testWidgets('new project opens images with progress from a bottom sheet', (
    tester,
  ) async {
    await open(tester, '/');
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    await tester.enterText(find.byType(TextField).last, 'Fresh project');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/images');
    expect(flow.p.name, 'Fresh project');
    expect(find.byType(StepProgressBar), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(tester.takeException(), isNull);
  });
  test('text bounds follow content and long text shrinks to the canvas', () {
    final row = flow.p.rows.first;
    final short = CanvasTextLayout.fit(
      LayerModel(id: 't', text: 'Hello', size: 64),
      flow.p,
      row,
      0,
    );
    final longer = CanvasTextLayout.fit(
      LayerModel(id: 't', text: 'Hello everyone', size: 64),
      flow.p,
      row,
      0,
    );
    final huge = CanvasTextLayout.fit(
      LayerModel(id: 't', text: List.filled(80, 'Hello').join(' '), size: 96),
      flow.p,
      row,
      0,
    );
    expect(longer.w, greaterThan(short.w));
    expect(huge.size, lessThan(96));
    expect(huge.w, lessThanOrEqualTo(.92));
    expect(huge.h, lessThan(1));
    expect(short.scaleText && short.preserveAspect, isTrue);
    final corner = ElementGeometry.resize(
      short,
      ElementHandle.bottomRight,
      const Offset(60, 30),
      Size(1200, 1200 / flow.p.ratio),
    );
    expect(corner.size, greaterThan(short.size));
  });
  test(
    'filename modes are stable, safe, unique and persisted per recipient',
    () {
      final p =
          flow.p
            ..sourceName = 'Recipients October.xlsx'
            ..filenameBase = 'Image';
      expect(OutputNames.all(p).values, ['Image 1', 'Image 2']);
      p
        ..filenameMode = 'column'
        ..filenameColumn = 'Course';
      expect(OutputNames.all(p).values, [
        'Creative design',
        'Creative design_2',
      ]);
      p
        ..filenameMode = 'custom'
        ..customFilenames = {'ada': 'Ada / Award.png', 'grace': 'Grace.pdf'};
      expect(OutputNames.all(p).values, ['Ada _ Award', 'Grace']);
      final restored = Project.fromJson(p.toJson());
      expect(OutputNames.all(restored), OutputNames.all(p));
      p.rows = p.rows.reversed.toList();
      expect(OutputNames.all(p)['ada'], 'Ada _ Award');
    },
  );
  test('print sizes and 4K report the generated pixel dimensions', () {
    final s =
        ExportSettings()
          ..paper = 'A4 landscape'
          ..dpi = 300;
    expect(ExportDimensions.pixels(flow.p, s), (3508, 2480));
    s.dpi = 600;
    expect(ExportDimensions.pixels(flow.p, s), (7016, 4961));
    s.longEdge = 3840;
    expect(ExportDimensions.pixels(flow.p, s).$1, 3840);
    s.paper = 'A4 portrait';
    expect(ExportDimensions.pixels(flow.p, s).$2, 3840);
  });
  test('status icons adapt to light and dark backgrounds', () {
    final light = systemStyle(Brightness.light, Colors.white),
        dark = systemStyle(Brightness.dark, Colors.black);
    expect(light.statusBarIconBrightness, Brightness.dark);
    expect(dark.statusBarIconBrightness, Brightness.light);
    expect(light.systemNavigationBarIconBrightness, Brightness.dark);
    expect(dark.systemNavigationBarIconBrightness, Brightness.light);
  });
  test('Android Downloads receives only the generated files on Save', () async {
    MethodCall? call;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DownloadService.channel, (value) async {
          call = value;
          return ['Image 1.png'];
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(DownloadService.channel, null),
    );
    expect(call, isNull);
    await DownloadService(
      platform: TargetPlatform.android,
    ).save(['/private/output/Image 1.png']);
    expect(call!.method, 'saveDownloads');
    expect(call!.arguments, {
      'paths': ['/private/output/Image 1.png'],
    });
  });
  for (final viewport in [const Size(390, 844), const Size(844, 390)]) {
    testWidgets('project modal has one keyboard inset at $viewport', (
      tester,
    ) async {
      await open(tester, '/', size: viewport);
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding(bottom: viewport.height * .4);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Save');
      expect(
        tester.getRect(save).bottom,
        lessThanOrEqualTo(viewport.height * .6),
      );
      expect(viewport.height * .6 - tester.getRect(save).bottom, lessThan(40));
      expect(tester.takeException(), isNull);
      await screenshot(
        tester,
        viewport.width < 400
            ? 'project-keyboard'
            : 'project-keyboard-landscape',
      );
      await closeSheet(tester);
    });
    testWidgets('filename sheet stays usable above keyboard at $viewport', (
      tester,
    ) async {
      await open(tester, '/preview', size: viewport);
      expect(find.text('Master'), findsNothing);
      await tester.tap(find.byTooltip('Filenames'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding(bottom: viewport.height * .38);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final input = find.byKey(const ValueKey('filename-static-name'));
      await tester.ensureVisible(input);
      await tester.enterText(input, 'Image');
      await tester.pumpAndSettle();
      final apply = find.widgetWithText(FilledButton, 'Apply filenames');
      expect(
        tester.getRect(apply).bottom,
        lessThanOrEqualTo(viewport.height * .62),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(apply);
      await tester.pumpAndSettle();
      expect(OutputNames.all(flow.p).values, ['Image 1', 'Image 2']);
    });
    testWidgets('watermark stays live while scrolling controls at $viewport', (
      tester,
    ) async {
      await open(tester, '/editor', size: viewport);
      final c = Get.find<EditorController>();
      c.watermark();
      await tester.pumpAndSettle();
      final preview = find.byKey(const ValueKey('watermark-live-preview'));
      expect(preview, findsOneWidget);
      final before = flow.p.layers.length;
      await tester.enterText(
        find.byKey(const ValueKey('watermark-text')),
        'REALTECH',
      );
      await tester.pumpAndSettle();
      expect(c.watermarkDraft.value!.text, 'REALTECH');
      expect(flow.p.layers, hasLength(before));
      final dense = find.text('Dense grid');
      await tester.ensureVisible(dense);
      await tester.tap(dense);
      await tester.pumpAndSettle();
      expect(tester.getRect(preview).top, greaterThanOrEqualTo(0));
      expect(c.watermarkDraft.value!.pattern, 'dense');
      await screenshot(
        tester,
        viewport.width < 400 ? 'watermark-live' : 'watermark-landscape',
      );
      await tester.tap(find.text('Save watermark'));
      await tester.pumpAndSettle();
      final mark = flow.p.layers.last;
      expect(mark.type, 'watermark');
      expect(mark.text, 'REALTECH');
      expect(mark.pattern, 'dense');
      final saved = mark.toJson();
      c.watermark();
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('watermark-text')),
        'DISCARD',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(flow.p.layers.last.toJson(), saved);
      flow.undo();
      c.refreshSelected();
      await tester.pumpAndSettle();
      expect(flow.p.layers, hasLength(before));
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'Preview custom filenames persist and search by the chosen name',
    (tester) async {
      await open(tester, '/preview');
      await tester.tap(find.byTooltip('Filenames'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Column name'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Course').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply filenames'));
      await tester.pumpAndSettle();
      expect(flow.p.filenameColumn, 'Course');
      expect(find.text('Creative design_2'), findsOneWidget);
      await screenshot(tester, 'preview-pages');
      await tester.tap(find.byTooltip('Filenames'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('custom-filename-ada')),
        'Ada award',
      );
      await tester.enterText(
        find.byKey(const ValueKey('custom-filename-grace')),
        'Grace award',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply filenames'));
      await tester.pumpAndSettle();
      expect(flow.p.customFilenames, {
        'ada': 'Ada award',
        'grace': 'Grace award',
      });
      await tester.enterText(find.byType(TextField), 'Ada award');
      await tester.pumpAndSettle();
      expect(find.text('Ada award'), findsWidgets);
      expect(find.text('Grace award'), findsNothing);
    },
  );
  testWidgets(
    'corner scaling and locked toolbar keep all actions predictable',
    (tester) async {
      await open(tester, '/editor');
      final c = Get.find<EditorController>();
      c.select(flow.p.layers[1]);
      await tester.pumpAndSettle();
      final before = c.selectedLayer.value!.size;
      await tester.drag(
        find.byKey(const ValueKey('resize-bottomRight')),
        const Offset(35, 20),
      );
      await tester.pumpAndSettle();
      expect(flow.p.layers[1].size, greaterThan(before));
      expect(find.byTooltip('Duplicate element'), findsOneWidget);
      expect(find.byTooltip('Delete element'), findsOneWidget);
      await screenshot(tester, 'text-resize');
      await tester.tap(find.byTooltip('Lock element'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Delete element'), findsNothing);
      expect(find.byKey(const ValueKey('resize-bottomRight')), findsNothing);
      expect(find.byKey(const ValueKey('rotation-handle')), findsOneWidget);
      await tester.tap(find.byTooltip('More element options'));
      await tester.pumpAndSettle();
      expect(find.text('Delete element'), findsNothing);
      expect(find.text('Unlock element'), findsOneWidget);
      await closeSheet(tester);
    },
  );
  testWidgets(
    'layer up/down arrows reorder the chosen row with page isolation',
    (tester) async {
      await open(tester, '/editor');
      final c = Get.find<EditorController>();
      flow.pageOnly.value = true;
      c.select(flow.visibleLayers[1]);
      c.showPanel('layers');
      await tester.pumpAndSettle();
      final original = flow.p.layers.map((l) => l.id).toList();
      await tester.ensureVisible(find.byTooltip('Move layer up').last);
      await tester.tap(find.byTooltip('Move layer up').last);
      await tester.pumpAndSettle();
      expect(flow.p.layers.map((l) => l.id), original);
      expect(flow.p.layersFor('ada').map((l) => l.id), [
        'name',
        'title',
        'course',
      ]);
      expect(flow.p.layersFor('grace').map((l) => l.id), original);
    },
  );
  testWidgets('export progress shows packaging and supports cancelling', (
    tester,
  ) async {
    await open(tester, '/export');
    final c = Get.find<ExportController>();
    c.busy.value = true;
    c.flow.exporting.value = true;
    c.done.value = c.total.value = 2;
    c.flow.exportStage.value = 'Packaging ZIP';
    await tester.pump();
    expect(find.text('Packaging ZIP'), findsWidgets);
    expect(
      tester
          .widget<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator).last,
          )
          .value,
      isNull,
    );
    await tester.tap(find.text('Cancel export'));
    await tester.pump();
    expect(c.cancelling.value, isTrue);
    expect(c.service.cancelled, isTrue);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Cancelling…'))
          .onPressed,
      isNull,
    );
    c.busy.value = false;
    c.flow.exporting.value = false;
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Export selected toggle never silently includes unselected pages',
    (tester) async {
      await open(tester, '/export');
      final c = Get.find<ExportController>();
      await tester.tap(find.byType(AppSwitchTile).first);
      await tester.pumpAndSettle();
      expect(find.text('Choose pages'), findsWidgets);
      await tester.tap(find.byType(CheckboxListTile).first);
      await tester.pump();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(c.settings.selected, isTrue);
      expect(c.pageCount, 1);
      c.flow.selectedPages.clear();
      await tester.pumpAndSettle();
      expect(c.pageCount, 0);
      expect(c.settings.selected, isTrue);
      final create = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Create 0 pages'),
      );
      expect(create.onPressed, isNull);
      c.change(() => c.settings.selected = false);
      await tester.pumpAndSettle();
      expect(c.pageCount, 2);
      await screenshot(tester, 'export-settings');
      c.result.value = ExportResult(
        ['/private/hidden/output.zip'],
        {},
        '/private/hidden',
      );
      await tester.pumpAndSettle();
      expect(find.text('Output files ready'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.textContaining('/private/hidden'), findsNothing);
      expect(find.text('Print PDF'), findsNothing);
      expect(find.text('Filename pattern'), findsNothing);
      await screenshot(tester, 'export-ready');
    },
  );
  testWidgets(
    'ready screen offers Save Share and compatible app shortcuts without duplicate actions',
    (tester) async {
      final sharing = DeferredSharing();
      final c = Get.put(ExportController(sharingService: sharing));
      await open(tester, '/export');
      c.result.value = ExportResult(['${root.path}/design.png'], {}, root.path);
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('Gmail'), findsOneWidget);
      await screenshot(tester, 'export-app-shortcuts');
      await tester.tap(find.text('WhatsApp'));
      await tester.pump();
      expect(c.sharing.value, isTrue);
      await c.share();
      await c.save();
      c.exportAgain();
      expect(sharing.calls, 1);
      expect(sharing.chosen?.id, 'com.whatsapp');
      expect(c.result.value, isNotNull);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
            .onPressed,
        isNull,
      );
      sharing.opened.complete();
      await tester.pumpAndSettle();
      expect(c.sharing.value, isFalse);
      await tester.tap(find.text('Export again'));
      await tester.pumpAndSettle();
      expect(c.result.value, isNull);
      expect(find.text('Export as & pages'), findsOneWidget);
      expect(c.shareTargets, isEmpty);
    },
  );

  test(
    'late app discovery cannot repopulate an export that was cleared',
    () async {
      final service = DeferredTargets();
      final c = Get.put(ExportController(sharingService: service));
      c.result.value = ExportResult(['${root.path}/design.png'], {}, root.path);
      c.exportAgain();
      service.pending.complete(const [
        ExportShareTarget(id: 'com.whatsapp', label: 'WhatsApp'),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(c.result.value, isNull);
      expect(c.shareTargets, isEmpty);
    },
  );

  testWidgets(
    'This page cannot silently edit the master when there are no recipients',
    (tester) async {
      flow.p.rows.clear();
      await open(tester, '/editor');
      final pill = tester.widget<OptionPill>(
        find.byWidgetPredicate(
          (widget) => widget is OptionPill && widget.label == 'This page',
        ),
      );
      expect(pill.onTap, isNull);
      expect(find.text('Master design'), findsOneWidget);
    },
  );

  testWidgets(
    'export blocks project navigation until the user cancels the running job',
    (tester) async {
      await open(tester, '/export');
      final c = Get.find<ExportController>();
      c.busy.value = true;
      flow.exporting.value = true;
      flow.cancelExport = c.cancel;
      await tester.pump();
      expect(
        tester
            .widget<IconButton>(
              find
                  .ancestor(
                    of: find.byTooltip('Projects'),
                    matching: find.byType(IconButton),
                  )
                  .first,
            )
            .onPressed,
        isNull,
      );
      final step = flow.p.step;
      flow.go(0);
      expect(flow.p.step, step);
      c.busy.value = false;
      flow.exporting.value = false;
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<IconButton>(
              find
                  .ancestor(
                    of: find.byTooltip('Projects'),
                    matching: find.byType(IconButton),
                  )
                  .first,
            )
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('select all in a filtered preview keeps earlier selections', (
    tester,
  ) async {
    await open(tester, '/preview');
    flow.selectedPages.add('ada');
    await tester.enterText(
      find.widgetWithText(TextField, 'Search pages'),
      'Grace',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    expect(flow.selectedPages, {'ada', 'grace'});
  });

  testWidgets('a late data-cell modal cannot change a different project', (
    tester,
  ) async {
    await open(tester, '/data');
    final c = Get.find<DataSheetController>();
    final pending = c.edit(flow.p.rows.first, 'Name');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Wrong project');
    flow.open(
      Project(id: 'next', name: 'Next')
        ..headers = ['Name']
        ..rows = [
          Recipient(id: 'ada', cells: {'Name': 'Original'}),
        ],
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await pending;
    expect(flow.p.rows.first.cells['Name'], 'Original');
  });

  testWidgets(
    'failed export never shows a success icon and disables output actions',
    (tester) async {
      await open(tester, '/export', dark: true);
      final c = Get.find<ExportController>();
      c.result.value = ExportResult([], {'ada': 'Image is missing'}, root.path);
      await tester.pumpAndSettle();
      expect(find.text('Some pages need attention'), findsOneWidget);
      expect(find.text('Output files ready'), findsNothing);
      expect(find.textContaining('0 files ·'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Share'),
            )
            .onPressed,
        isNull,
      );
      await screenshot(tester, 'export-failure-dark');
    },
  );

  testWidgets(
    'new text and live typing stay on one line, then move from the center',
    (tester) async {
      await open(tester, '/editor');
      final c = Get.find<EditorController>();
      c.addText();
      await tester.pumpAndSettle();
      expect(c.inlineText.text, 'Your Text');
      final initial = c.selectedLayer.value!.w;
      for (final value in [
        'Your Text',
        'Your Text expands horizontally as you type a sentence',
      ]) {
        await tester.enterText(
          find.byKey(const ValueKey('inline-canvas-text')),
          value,
        );
        await tester.pumpAndSettle();
        final editable =
            tester
                .state<EditableTextState>(find.byType(EditableText))
                .renderEditable;
        final boxes = editable.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: value.length),
        );
        expect(boxes.map((b) => b.top).toSet(), hasLength(1), reason: value);
      }
      expect(c.selectedLayer.value!.w, greaterThan(initial));
      await tester.enterText(
        find.byKey(const ValueKey('inline-canvas-text')),
        'Your Text',
      );
      await tester.pumpAndSettle();
      expect(c.selectedLayer.value!.size, 64);
      await screenshot(tester, 'text-horizontal-edit');
      c.endTextEdit();
      await tester.pumpAndSettle();
      final left = tester.getCenter(find.byKey(const ValueKey('resize-left'))),
          right = tester.getCenter(find.byKey(const ValueKey('resize-right')));
      final before = c.selectedLayer.value!.copy();
      final gesture = await tester.startGesture((left + right) / 2);
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(c.selectedLayer.value!.x, greaterThan(before.x));
      expect(c.selectedLayer.value!.size, before.size);
      expect(c.editingText.value, isFalse);
      expect(find.byKey(const ValueKey('move-handle')), findsOneWidget);
      await screenshot(tester, 'text-precise-handles');
      final x = c.selectedLayer.value!.x;
      await tester.drag(
        find.byKey(const ValueKey('move-handle')),
        const Offset(20, 15),
      );
      await tester.pumpAndSettle();
      expect(c.selectedLayer.value!.x, greaterThan(x));
    },
  );

  testWidgets(
    'imported image frame fits pixels and edge resizing grows the image',
    (tester) async {
      await open(tester, '/editor');
      final c = Get.find<EditorController>(),
          file = File('${root.path}/photo.png');
      await tester.runAsync(
        () => file.writeAsBytes(
          img.encodePng(img.Image(width: 400, height: 100)),
        ),
      );
      await tester.runAsync(() => c.insertImage(file.path, name: 'Photo.png'));
      await tester.pumpAndSettle();
      final before = c.selectedLayer.value!.copy();
      expect(before.w * flow.p.ratio / before.h, closeTo(4, 1e-6));
      expect(before.text, 'Photo.png');
      final top = before.y;
      await tester.drag(
        find.byKey(const ValueKey('resize-bottom')),
        const Offset(0, 25),
      );
      await tester.pumpAndSettle();
      final grown = c.selectedLayer.value!;
      expect(grown.h, greaterThan(before.h));
      expect(grown.w, greaterThan(before.w));
      expect(grown.y, closeTo(top, 1e-6));
      expect(grown.w * flow.p.ratio / grown.h, closeTo(4, 1e-6));
      await screenshot(tester, 'image-resize');
      c.toggleImageProportions();
      await tester.pumpAndSettle();
      expect(c.selectedLayer.value!.fit, 'stretch');
    },
  );

  testWidgets('QR asks for a column and shapes show visual choices', (
    tester,
  ) async {
    await open(tester, '/editor');
    final c = Get.find<EditorController>();
    final adding = c.addQr();
    await tester.pumpAndSettle();
    expect(find.text('QR code content'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Add QR code'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const ValueKey('qr-column')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Course').last);
    await tester.pumpAndSettle();
    await screenshot(tester, 'qr-column-picker');
    await tester.tap(find.text('Add QR code'));
    await tester.pumpAndSettle();
    await adding;
    expect(c.selectedLayer.value!.text, '{Course}');
    expect(c.selectedLayer.value!.type, 'qr');
    final editing = c.editQr();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom content'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('qr-custom')),
      'https://example.com/check',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Update QR code'));
    await tester.tap(find.text('Update QR code'));
    await tester.pumpAndSettle();
    await editing;
    expect(c.selectedLayer.value!.text, 'https://example.com/check');
    final shape = c.shape();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shape-star')), findsOneWidget);
    await screenshot(tester, 'shape-previews');
    await tester.tap(find.byKey(const ValueKey('shape-star')));
    await tester.pumpAndSettle();
    await shape;
    expect(c.selectedLayer.value!.text, 'star');
    expect(c.selectedLayer.value!.type, 'shape');
  });

  testWidgets('worksheet modal validates headers and merges all sheets', (
    tester,
  ) async {
    await open(tester, '/data');
    final sheets = {
      'A': [
        ['Name', 'Code'],
        ['Ada', '001'],
      ],
      'Blank': <List<String>>[],
      'B': [
        ['Code', 'NAME'],
        ['002', 'Grace'],
      ],
    };
    final importing = showAppSheet<(List<String>, List<Recipient>)>(
      'Import spreadsheet',
      SpreadsheetImportSheet(
        sheets: sheets,
        convert: (s, n, h) async => SpreadsheetService.merge(s, n, h),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('header-row-A')), '0');
    await tester.ensureVisible(find.text('Import data'));
    await tester.tap(find.text('Import data'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a valid header row.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('header-row-A')), '1');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('All sheets'));
    await tester.tap(find.text('All sheets'));
    await tester.pumpAndSettle();
    await screenshot(tester, 'worksheet-merge-all');
    await tester.ensureVisible(find.text('Import data'));
    await tester.tap(find.text('Import data'));
    await tester.pumpAndSettle();
    final result = await importing;
    expect(result!.$1, ['Name', 'Code']);
    expect(result.$2.map((r) => r.cells['Name']), ['Ada', 'Grace']);
  });

  testWidgets(
    'page picker discards cancellation and applies a validated range',
    (tester) async {
      await open(tester, '/export');
      final c = Get.find<ExportController>();
      final selecting = const ExportView().choosePages();
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile).first);
      await tester.pump();
      Get.back();
      await tester.pumpAndSettle();
      await selecting;
      expect(c.flow.selectedPages, isEmpty);
      expect(c.settings.selected, isFalse);
      final again = const ExportView().choosePages();
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('export-page-range')),
        '3',
      );
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pages must be between'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('export-page-range')),
        '2',
      );
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      await screenshot(tester, 'export-page-ranges');
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await again;
      expect(c.flow.selectedPages, {'grace'});
      expect(c.settings.selected, isTrue);
      expect(c.pageCount, 1);
    },
  );
  testWidgets(
    'selected worksheet mode imports only chosen sheets in landscape',
    (tester) async {
      await open(tester, '/data', size: const Size(844, 390), dark: true);
      final sheets = {
        'A': [
          ['Name'],
          ['Ada'],
        ],
        'B': [
          ['Name'],
          ['Grace'],
        ],
      };
      final importing = showAppSheet<(List<String>, List<Recipient>)>(
        'Import spreadsheet',
        SpreadsheetImportSheet(
          sheets: sheets,
          convert: (s, n, h) async => SpreadsheetService.merge(s, n, h),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Selected sheets'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(CheckboxListTile).last);
      await tester.tap(find.byType(CheckboxListTile).last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Import data'));
      await screenshot(tester, 'worksheet-selected-landscape');
      await tester.tap(find.text('Import data'));
      await tester.pumpAndSettle();
      final result = await importing;
      expect(result!.$2.map((r) => r.cells['Name']), ['Grace']);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('dismissing a pending worksheet merge never pops the Data page', (
    tester,
  ) async {
    await open(tester, '/data');
    final pending = Completer<(List<String>, List<Recipient>)>();
    final importing = showAppSheet<(List<String>, List<Recipient>)>(
      'Import spreadsheet',
      SpreadsheetImportSheet(
        sheets: {
          'A': [
            ['Name'],
            ['Ada'],
          ],
        },
        convert: (_, __, ___) => pending.future,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import data'));
    await tester.pump();
    Get.back();
    await tester.pumpAndSettle();
    expect(await importing, isNull);
    pending.complete((
      ['Name'],
      [
        Recipient(id: 'test', cells: {'Name': 'Ada'}),
      ],
    ));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/data');
    expect(tester.takeException(), isNull);
  });
}
