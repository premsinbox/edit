import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:bulk_certificate_editor/core/theme/app_theme.dart';
import 'package:bulk_certificate_editor/data/database/app_database.dart';
import 'package:bulk_certificate_editor/data/repositories/project_repository.dart';
import 'package:bulk_certificate_editor/data/services/app_settings.dart';
import 'package:bulk_certificate_editor/features/editor/project_flow_controller.dart';
import 'package:bulk_certificate_editor/features/editor/editor_controller.dart';
import 'package:bulk_certificate_editor/features/export/export_controller.dart';
import 'package:bulk_certificate_editor/features/preview/production_workspace.dart';
import 'package:bulk_certificate_editor/features/preview/generation_history.dart';
import 'package:bulk_certificate_editor/domain/entities/project.dart';
import 'package:bulk_certificate_editor/routes/app_pages.dart';

class AddonMemoryFlow extends ProjectFlowController {
  @override
  void touched() {
    p.edited = DateTime.now();
    revision.value++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late AppDatabase db;
  late ProjectFlowController flow;
  const capture = ValueKey('code-capture');
  setUpAll(() async {
    await (FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
  });
  setUp(() async {
    Get.testMode = true;
    root = await Directory.systemTemp.createTemp('bulk-code-ui-');
    db = AppDatabase.memory();
    Get.put(ProjectRepository(db, root));
    Get.put(AppSettings(root));
    flow = Get.put<ProjectFlowController>(AddonMemoryFlow(), permanent: true);
    final p =
        Project(id: 'codes', name: 'Code labels')
          ..generationMode = 'qr'
          ..ratio = 1
          ..completed = 4
          ..headers = ['Code']
          ..rows = [
            Recipient(id: 'a', cells: {'Code': 'ITEM-001'}),
            Recipient(id: 'b', cells: {'Code': 'ITEM-002'}),
          ]
          ..layers = [
            LayerModel(
              id: 'code',
              type: 'qr',
              text: '{Code}',
              x: 0,
              y: 0,
              w: 1,
              h: 1,
              color: 0xff000000,
              code: CodeOptions(enabled: true, rejectDuplicates: true),
            ),
          ];
    flow.open(p);
    await Get.find<ProjectRepository>().save(p);
  });
  tearDown(() async {
    flow.project.value = null;
    Get.reset();
    await db.close();
    await root.delete(recursive: true);
  });
  Future<void> open(
    WidgetTester tester,
    String route, {
    Size size = const Size(390, 844),
    bool dark = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final step = [
      '/images',
      '/data',
      '/editor',
      '/preview',
      '/export',
    ].indexOf(route);
    if (step >= 0) flow.p.step = step;
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.build(false),
        darkTheme: AppTheme.build(true),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        initialRoute: route,
        getPages: AppPages.pages,
        builder: (_, child) => RepaintBoundary(key: capture, child: child!),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  Future<void> shot(WidgetTester tester, String name) async {
    final folder = Platform.environment['BULK_CODE_SCREENSHOTS'];
    if (folder == null) return;
    await tester.pump();
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(capture),
      );
      final image = await boundary.toImage(pixelRatio: 2),
          bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(folder).create(recursive: true);
      await File('$folder/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> waitFor(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 160 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    expect(done(), isTrue);
    await tester.pumpAndSettle();
  }

  for (final route in ['/images', '/data', '/editor', '/preview', '/export']) {
    for (final wide in [false, true]) {
      testWidgets(
        'code $route fits ${wide ? 'landscape' : 'portrait'} in dark theme',
        (tester) async {
          await open(
            tester,
            route,
            size: wide ? const Size(844, 390) : const Size(390, 844),
            dark: true,
          );
          expect(tester.takeException(), isNull);
          await shot(
            tester,
            '${route.substring(1)}-${wide ? 'landscape' : 'portrait'}',
          );
        },
      );
    }
  }
  testWidgets('Setup recovers after deleting the last code element', (
    tester,
  ) async {
    flow.p.layers.clear();
    await open(tester, '/images');
    expect(find.text('Add code element'), findsOneWidget);
    await tester.tap(find.text('Add code element'));
    await tester.pumpAndSettle();
    expect(flow.p.layers.single.isCode, isTrue);
    expect(flow.p.layers.single.text, '{Code}');
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'the primary column selector changes code content without adding text',
    (tester) async {
      flow.p.headers.add('URL');
      for (final row in flow.p.rows) {
        row.cells['URL'] = 'https://example.org/${row.id}';
      }
      await open(tester, '/data');
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('URL').last);
      await tester.pumpAndSettle();
      expect(flow.p.layers.single.text, '{URL}');
      expect(flow.p.layers, hasLength(1));
    },
  );
  testWidgets(
    'dashboard QR and barcode modes create through the existing project flow',
    (tester) async {
      await open(tester, '/');
      expect(find.text('Certificate'), findsOneWidget);
      expect(find.text('QR Code'), findsOneWidget);
      expect(find.text('Barcode'), findsOneWidget);
      await tester.tap(find.text('Barcode'));
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Inventory labels');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pump();
      await waitFor(tester, () => Get.currentRoute == '/images');
      expect(flow.p.generationMode, 'barcode');
      expect(flow.p.layers.single.type, 'barcode');
      expect(flow.p.step, 0);
      await shot(tester, 'dashboard-created-barcode');
    },
  );
  testWidgets(
    'pasted data uses the existing recipient table and design binding',
    (tester) async {
      await open(tester, '/data');
      await tester.tap(find.text('Paste list'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('code-pasted-list')),
        '001\n002\n003',
      );
      await tester.ensureVisible(find.text('Use data'));
      await tester.tap(find.text('Use data'));
      await tester.pump();
      await waitFor(tester, () => flow.p.rows.length == 3);
      expect(flow.p.rows.map((r) => r.cells['Code']), ['001', '002', '003']);
      expect(flow.p.layers.single.text, '{Code}');
      await shot(tester, 'pasted-data');
    },
  );
  testWidgets(
    'auto sequence adds 1000 values through the existing Data screen',
    (tester) async {
      await open(tester, '/data');
      await tester.tap(find.text('Auto sequence'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Prefix (optional)'),
        'ID-',
      );
      await tester.ensureVisible(find.text('Use data'));
      await tester.tap(find.text('Use data'));
      await waitFor(tester, () => flow.p.rows.length == 1000);
      expect(flow.p.rows.first.cells['Code'], 'ID-1');
      expect(flow.p.rows.last.cells['Code'], 'ID-1000');
      expect(flow.p.layers.single.text, '{Code}');
    },
  );
  testWidgets(
    'the original certificate editor can insert a mapped barcode field',
    (tester) async {
      flow.p.generationMode = 'certificate';
      flow.p.layers = [];
      await open(tester, '/editor');
      final c = Get.find<EditorController>();
      final pending = c.addBarcode();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('qr-column')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Code').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add barcode'));
      await tester.tap(find.text('Add barcode'));
      await tester.pumpAndSettle();
      await pending;
      expect(flow.p.generationMode, 'certificate');
      expect(flow.p.layers.single.type, 'barcode');
      expect(flow.p.layers.single.text, '{Code}');
      await shot(tester, 'certificate-barcode-element');
    },
  );
  testWidgets(
    'production preview opens from the existing preview and supports fit, actual size and guides',
    (tester) async {
      await open(tester, '/preview');
      await tester.tap(find.byTooltip('Zoom preview').first);
      await tester.pumpAndSettle();
      expect(find.byType(ProductionWorkspace), findsOneWidget);
      await waitFor(
        tester,
        () => find.byType(InteractiveViewer).evaluate().isNotEmpty,
      );
      expect(find.text('Fit'), findsOneWidget);
      expect(find.widgetWithText(TextButton, '100%'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, '100%'));
      await tester.pump();
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      expect(
        viewer.transformationController!.value.getMaxScaleOnAxis(),
        closeTo(1, .001),
      );
      await tester.tap(find.text('Fit'));
      await tester.pump();
      expect(
        viewer.transformationController!.value.getMaxScaleOnAxis(),
        lessThan(1),
      );
      await shot(tester, 'production-workspace');
      await tester.tap(find.text('Size & layout'));
      await tester.pumpAndSettle();
      expect(find.text('Output size & layout'), findsOneWidget);
      await shot(tester, 'production-size-sheet');
      Get.back<void>();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'certificate custom sizes keep physical dimensions across unit changes and reopening',
    (tester) async {
      flow.p.generationMode = 'certificate';
      flow.p.layers.clear();
      await open(tester, '/export');
      final c = Get.find<ExportController>();
      c.change(() {
        c.settings.customSize = true;
        c.settings.customWidth = 210;
        c.settings.customHeight = 297;
        c.settings.unit = 'mm';
      });
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('inch'),
        250,
        scrollable:
            find
                .byWidgetPredicate(
                  (w) =>
                      w is Scrollable && w.axisDirection == AxisDirection.down,
                )
                .first,
      );
      await tester.tap(find.text('inch'));
      await tester.pumpAndSettle();
      expect(c.settings.customWidth, closeTo(210 / 25.4, .0001));
      expect(flow.p.codeLayout.widthMm, closeTo(210, .0001));
      expect(flow.p.codeLayout.customCertificate, isTrue);
      expect(flow.p.codeLayout.unit, 'inch');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'a completed code export records history and can reopen without a new project',
    (tester) async {
      await open(tester, '/export');
      final c = Get.find<ExportController>();
      c.settings.format = 'svg';
      c.settings.zip = false;
      late Future<void> pending;
      await tester.runAsync(() async {
        pending = c.run();
      });
      await tester.pump();
      await tester.runAsync(() => pending);
      await tester.pumpAndSettle();
      expect(c.result.value!.failed, isEmpty);
      expect(flow.p.generationHistory, hasLength(1));
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('Print'), findsOneWidget);
      await shot(tester, 'code-export-ready');
      c.exportAgain();
      await tester.pumpAndSettle();
      final showing = openGenerationHistory(flow);
      await tester.pumpAndSettle();
      await tester.tap(find.text('SVG · 2 pages'));
      await waitFor(tester, () => c.result.value != null);
      await showing;
      expect(c.result.value, isNotNull);
      expect(flow.p.generationHistory, hasLength(1));
    },
  );
}
