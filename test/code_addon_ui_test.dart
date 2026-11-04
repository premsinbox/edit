import 'dart:io';
import 'dart:async';
import 'package:bulk_certificate_editor/data/services/code_sheet_renderer.dart';
import 'package:bulk_certificate_editor/features/ads/ads_service.dart';
import 'package:bulk_certificate_editor/features/dashboard/dashboard_controller.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:file_picker/file_picker.dart';
import 'package:bulk_certificate_editor/features/data_sheet/data_sheet_controller.dart';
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

class CodeUploadPicker extends FilePicker {
  CodeUploadPicker(this.path);
  final String path;
  List<String>? extensions;
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    extensions = allowedExtensions;
    return FilePickerResult([
      PlatformFile(name: 'links.csv', path: path, size: 40),
    ]);
  }
}

class AddonMemoryFlow extends ProjectFlowController {
  @override
  void touched() {
    p.edited = DateTime.now();
    revision.value++;
  }
}

class DeferredNavigationAds extends AdsService {
  final dismissal = Completer<void>();
  int calls = 0;
  @override
  bool qualifies(
    int from,
    int to, {
    bool keyboard = false,
    bool busy = false,
  }) => !keyboard && !busy && to > from;
  @override
  Future<void> beforeNavigation() {
    calls++;
    return dismissal.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late AppDatabase db;
  late ProjectFlowController flow;
  const capture = ValueKey('code-capture');
  setUpAll(() async {
    FilePicker.platform = CodeUploadPicker('');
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
    double textScale = 1,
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
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: RepaintBoundary(key: capture, child: child!),
            ),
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
    'code setup makes surrounding space live and keeps a single undo step',
    (tester) async {
      await open(tester, '/images');
      expect(find.text('Design'), findsNothing);
      expect(find.text('Code size'), findsOneWidget);
      final before = flow.p.layers.single.code.margin;
      await tester.drag(
        find.byKey(const ValueKey('code-surrounding-space')),
        const Offset(90, 0),
      );
      await tester.pumpAndSettle();
      expect(flow.p.layers.single.code.margin, isNot(before));
      flow.undo();
      await tester.pumpAndSettle();
      expect(flow.p.layers.single.code.margin, before);
    },
  );
  testWidgets(
    'locked code remains protected and has an explicit unlock action',
    (tester) async {
      flow.p.layers.single.locked = true;
      await open(tester, '/images');
      expect(
        tester
            .widget<Slider>(
              find.byKey(const ValueKey('code-surrounding-space')),
            )
            .onChanged,
        isNull,
      );
      await tester.ensureVisible(find.text('Unlock code to edit'));
      await tester.tap(find.text('Unlock code to edit'));
      await tester.pumpAndSettle();
      expect(flow.p.layers.single.locked, isFalse);
    },
  );
  testWidgets('Data exposes upload and skips the optional editor for codes', (
    tester,
  ) async {
    await open(tester, '/data');
    expect(find.text('Upload'), findsOneWidget);
    expect(find.text('Add text'), findsNothing);
    expect(find.text('Design'), findsNothing);
    await tester.tap(find.text('Next: Preview'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/preview');
    expect(find.byTooltip('Generation history'), findsNothing);
  });
  testWidgets(
    'sheet choices and page selection preview exactly the selected rows',
    (tester) async {
      flow.p.rows = List.generate(
        20,
        (i) => Recipient(id: 'row-$i', cells: {'Code': 'ITEM-$i'}),
      );
      await open(tester, '/preview');
      await tester.tap(find.text('3 × 4'));
      await tester.pumpAndSettle();
      expect(flow.p.codeLayout.capacity, 12);
      await tester.tap(find.text('Choose pages'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile).last);
      await tester.pump();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(flow.selectedPages.toSet(), {
        for (var i = 12; i < 20; i++) 'row-$i',
      });
      expect(find.text('8 codes · 1 page'), findsOneWidget);
      await shot(tester, 'selected-3x4-sheet');
      await tester.tap(find.text('Next: Export'));
      await tester.pumpAndSettle();
      final c = Get.find<ExportController>();
      expect(c.settings.format, 'pdf');
      expect(c.settings.selected, isTrue);
      expect(c.pageCount, 8);
      expect(c.outputPageCount, 1);
      expect(find.byTooltip('Generation history'), findsNothing);
    },
  );
  testWidgets(
    'destination recommendations preserve Preview layout and physical pixel dimensions',
    (tester) async {
      flow.p.codeLayout
        ..unit = 'px'
        ..width = 600
        ..height = 300
        ..dpi = 300
        ..usePreset('3x3');
      final original = flow.p.codeLayout.toJson();
      await open(tester, '/export');
      final c = Get.find<ExportController>();
      expect(c.destination.value, 'printing');
      expect(c.settings.format, 'pdf');
      expect(c.outputLayout.capacity, 9);
      expect(find.text('3 × 3'), findsNothing);
      expect(find.text('Custom'), findsNothing);
      await tester.tap(find.text('Mobile'));
      await tester.pumpAndSettle();
      expect(c.settings.format, 'png');
      expect(c.settings.longEdge, 1920);
      expect(c.outputLayout.capacity, 1);
      expect(c.outputLayout.dpi, 150);
      expect(c.outputLayout.widthMm, closeTo(flow.p.codeLayout.widthMm, .0001));
      expect(
        c.outputLayout.heightMm,
        closeTo(flow.p.codeLayout.heightMm, .0001),
      );
      expect(flow.p.codeLayout.toJson(), original);
      c.busy.value = true;
      c.chooseDestination('printing');
      expect(c.destination.value, 'mobile');
      c.busy.value = false;
      c.chooseDestination('printing');
      await tester.pumpAndSettle();
      expect(c.settings.format, 'pdf');
      expect(c.outputLayout.capacity, 9);
      expect(flow.p.codeLayout.toJson(), original);
    },
  );
  testWidgets(
    'Custom updates live artwork without changing the document before Apply',
    (tester) async {
      await open(tester, '/preview');
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      final live = find.byKey(const ValueKey('live-layout-preview'));
      final initial = flow.p.codeLayout.width;
      expect(live, findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Output width'),
        '65',
      );
      await tester.pump();
      expect(
        tester.widget<CodeSheetThumbnail>(live).project.codeLayout.width,
        65,
      );
      expect(flow.p.codeLayout.width, initial);
      await shot(tester, 'custom-live-preview');
      expect(
        identical(tester.widget<CodeSheetThumbnail>(live).project, flow.p),
        isFalse,
      );
      Get.back<void>();
      await tester.pumpAndSettle();
      expect(flow.p.codeLayout.width, initial);
    },
  );
  testWidgets('Custom preview stays visible with the landscape keyboard', (
    tester,
  ) async {
    await open(tester, '/preview', size: const Size(844, 390));
    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 170);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final width = find.widgetWithText(TextFormField, 'Output width');
    await tester.ensureVisible(width);
    await tester.enterText(width, '60');
    await tester.pump();
    final live = find.byKey(const ValueKey('live-layout-preview'));
    expect(
      tester.widget<CodeSheetThumbnail>(live).project.codeLayout.width,
      60,
    );
    expect(tester.getRect(live).bottom, lessThanOrEqualTo(220));
    expect(tester.takeException(), isNull);
    Get.back<void>();
    await tester.pumpAndSettle();
  });
  testWidgets(
    'ad failure releases the navigation gate and repeated taps navigate once',
    (tester) async {
      await open(tester, '/data');
      final ads =
          Get.put<AdsService>(DeferredNavigationAds()) as DeferredNavigationAds;
      flow.go(3);
      flow.go(4);
      expect(ads.calls, 1);
      expect(flow.navigationLocked, isTrue);
      expect(flow.p.step, 1);
      ads.dismissal.completeError(StateError('SDK unavailable'));
      await tester.pumpAndSettle();
      expect(Get.currentRoute, '/preview');
      expect(flow.p.step, 3);
      expect(flow.navigationLocked, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'combined code category includes existing QR and barcode projects',
    (tester) async {
      await Get.find<ProjectRepository>().save(
        Project(id: 'barcodes', name: 'Existing barcodes')
          ..generationMode = 'barcode',
      );
      await Get.find<ProjectRepository>().save(
        Project(id: 'certificates', name: 'Existing certificates'),
      );
      await open(tester, '/');
      final dashboard = Get.find<DashboardController>();
      await tester.tap(find.text('QR & barcodes'));
      await tester.pumpAndSettle();
      expect(dashboard.filtered.map((p) => p.id).toSet(), {
        'barcodes',
        'codes',
      });
      expect(dashboard.categoryCount(true), 2);
      await tester.tap(find.text('Certificates & images'));
      await tester.pumpAndSettle();
      expect(dashboard.filtered.map((p) => p.id).toList(), ['certificates']);
      await shot(tester, 'bento-dashboard');
    },
  );
  testWidgets(
    'custom layout cancels cleanly and keeps the keyboard field stable',
    (tester) async {
      await open(tester, '/preview');
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      final width = find.widgetWithText(TextFormField, 'Output width');
      await tester.enterText(width, '55');
      await tester.pump();
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: width, matching: find.byType(EditableText)),
            )
            .focusNode
            .hasFocus,
        isTrue,
      );
      Get.back<void>();
      await tester.pumpAndSettle();
      expect(flow.p.codeLayout.width, 40);
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Output width'),
        '55',
      );
      await tester.pump();
      await tester.ensureVisible(find.text('Apply'));
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(flow.p.codeLayout.width, 55);
    },
  );
  testWidgets(
    'Upload imports CSV into the code column through the existing import sheet',
    (tester) async {
      final file = await tester.runAsync(
        () => File(
          '${root.path}/links.csv',
        ).writeAsString('URL\nhttps://example.org/a\nhttps://example.org/b\n'),
      );
      final originalPicker = FilePicker.platform,
          picker = CodeUploadPicker(file!.path);
      FilePicker.platform = picker;
      addTearDown(() => FilePicker.platform = originalPicker);
      await open(tester, '/data');
      await tester.tap(find.text('Upload'));
      for (
        var i = 0;
        i < 120 && find.text('Import data').evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pump(const Duration(milliseconds: 400));
      expect(picker.extensions, containsAll(['csv', 'xlsx', 'tsv']));
      expect(find.text('Import data'), findsOneWidget);
      await tester.ensureVisible(find.text('Import data'));
      await tester.tap(find.text('Import data'));
      await waitFor(tester, () => flow.p.headers.first == 'URL');
      expect(flow.p.layers.single.text, '{URL}');
      expect(flow.p.rows.first.cells['URL'], 'https://example.org/a');
    },
  );
  testWidgets(
    'renaming a mapped column updates the QR label and page overrides',
    (tester) async {
      flow.p.layers.single.code.label = true;
      flow.p.layers.single.code.labelText = '{Code}';
      flow.p.overrides['a'] = {
        'code': {
          'code':
              (flow.p.layers.single.code.copy()..labelText = 'ID {Code}')
                  .toJson(),
        },
      };
      await open(tester, '/data');
      final pending = Get.find<DataSheetController>().manageColumn('Code');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename column'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Value');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      await pending;
      expect(flow.p.layers.single.text, '{Value}');
      expect(flow.p.layers.single.code.labelText, '{Value}');
      expect(flow.p.layersFor('a').single.code.labelText, 'ID {Value}');
    },
  );
  for (final route in ['/images', '/data', '/preview', '/export']) {
    testWidgets('barcode $route supports larger text on a compact phone', (
      tester,
    ) async {
      flow.p.generationMode = 'barcode';
      flow.p.layers.single.type = 'barcode';
      flow.p.layers.single.code.kind = 'code128';
      flow.p.codeLayout.width = 60;
      flow.p.codeLayout.height = 30;
      flow.p.ratio = 2;
      await open(
        tester,
        route,
        size: const Size(375, 812),
        textScale: 1.35,
        dark: true,
      );
      expect(tester.takeException(), isNull);
      await shot(tester, 'large-barcode-${route.substring(1)}');
    });
  }
  testWidgets(
    'code search keeps filename search and row editing available without changing print selection',
    (tester) async {
      await open(tester, '/preview');
      await tester.tap(find.byTooltip('Find a code'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('code-search')),
        'ITEM-002',
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Edit this code'), findsOneWidget);
      await tester.tap(find.byTooltip('Edit this code'));
      await tester.pumpAndSettle();
      expect(Get.currentRoute, '/editor');
      expect(flow.pageOnly.value, isTrue);
      expect(flow.recipient!.id, 'b');
      expect(flow.selectedPages, isEmpty);
    },
  );
  testWidgets(
    'dashboard QR and barcode modes create through the existing project flow',
    (tester) async {
      await open(tester, '/');
      expect(find.text('Certificates & images'), findsOneWidget);
      expect(find.text('QR & barcodes'), findsOneWidget);
      expect(find.text('Barcode'), findsNothing);
      await tester.tap(find.text('QR & barcodes'));
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Inventory labels');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pump();
      await waitFor(tester, () => Get.currentRoute == '/images');
      expect(flow.p.generationMode, 'qr');
      await tester.tap(find.text('Code type'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Code 128'));
      await tester.pumpAndSettle();
      expect(flow.p.layers.single.type, 'barcode');
      expect(flow.p.step, 0);
      await shot(tester, 'dashboard-created-barcode');
    },
  );
  testWidgets(
    'pasted data uses the existing recipient table and design binding',
    (tester) async {
      await open(tester, '/data');
      await tester.tap(find.text('Text'));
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
      await tester.tap(find.text('Sequence'));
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
      flow.p.codeLayout.usePreset('3x3');
      await open(tester, '/preview');
      await tester.tap(find.widgetWithText(TextButton, 'Zoom').first);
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
      expect(find.text('Print layout'), findsOneWidget);
      expect(find.byKey(const ValueKey('live-layout-preview')), findsOneWidget);
      await shot(tester, 'production-size-sheet');
      Get.back<void>();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'certificate pixel sizes survive recommendations and mobile format changes',
    (tester) async {
      flow.p.generationMode = 'certificate';
      flow.p.layers.clear();
      flow.p.codeLayout
        ..customCertificate = true
        ..unit = 'px'
        ..width = 2400
        ..height = 1200
        ..dpi = 600;
      final original = flow.p.codeLayout.toJson();
      await open(tester, '/export');
      final c = Get.find<ExportController>();
      expect(c.destination.value, 'mobile');
      expect(c.settings.customWidth, 600);
      c.change(() => c.settings.format = 'jpg');
      expect(flow.p.codeLayout.toJson(), original);
      c.chooseDestination('printing');
      await tester.pumpAndSettle();
      expect(c.settings.customWidth, 2400);
      expect(c.settings.dpi, 600);
      c.change(() => c.settings.format = 'pdf');
      expect(flow.p.codeLayout.toJson(), original);
    },
  );
  testWidgets('required ad privacy choices appear directly in Settings', (
    tester,
  ) async {
    final ads = Get.put(AdsService());
    ads.privacyRequired.value = true;
    await open(tester, '/settings');
    await tester.scrollUntilVisible(
      find.text('Ad privacy choices'),
      200,
      scrollable:
          find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
    );
    expect(find.text('Ad privacy choices'), findsOneWidget);
    expect(find.text('Open-source licenses'), findsOneWidget);
  });
  testWidgets(
    'certificate custom sizes keep physical dimensions across unit changes and reopening',
    (tester) async {
      flow.p.generationMode = 'certificate';
      flow.p.layers.clear();
      await open(tester, '/export');
      final c = Get.find<ExportController>();
      c.chooseDestination('printing');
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
      await tester.tap(find.text('SVG · 2 codes'));
      await waitFor(tester, () => c.result.value != null);
      await showing;
      expect(c.result.value, isNotNull);
      expect(flow.p.generationHistory, hasLength(1));
    },
  );
}
