import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:bulk_certificate_editor/bloc/dashboard/dashboard_controller.dart';
import 'package:bulk_certificate_editor/bloc/project/project_controller.dart';
import 'package:bulk_certificate_editor/data/models/background_image_model.dart';
import 'package:bulk_certificate_editor/data/models/certificate_element.dart';
import 'package:bulk_certificate_editor/data/models/certificate_project.dart';
import 'package:bulk_certificate_editor/data/models/certificate_row.dart';
import 'package:bulk_certificate_editor/data/models/crop_data.dart';
import 'package:bulk_certificate_editor/ui/dashboard/dashboard_screen.dart';
import 'package:bulk_certificate_editor/ui/editor/project_editor_screen.dart';
import 'package:bulk_certificate_editor/ui/widgets/canvas/certificate_canvas.dart';
import 'package:bulk_certificate_editor/ui/widgets/canvas/image_crop_editor.dart';

import 'bulk_workflow_test.dart' show MemoryRepository;

class DashboardRepository extends MemoryRepository {
  @override
  Future<List<CertificateProject>> listProjects() async => [
    CertificateProject.empty(
      name: 'A very long project title that should stay on one line',
    ),
  ];
}

void viewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

ProjectController editor({bool ready = true}) {
  final controller = Get.put(
    ProjectController(
      repository: MemoryRepository(),
      initialProject: CertificateProject.empty().copyWith(
        backgrounds:
            ready
                ? const [BackgroundImageModel(id: 'master', name: 'Master')]
                : const [],
        rows:
            ready
                ? const [
                  CertificateRow(values: {'Name': 'Ada', 'Role': 'Lead'}),
                ]
                : const [],
        masterElements:
            ready
                ? const [
                  CertificateElement(
                    id: 'text',
                    type: CertificateElementType.text,
                    template: '{Name}',
                    rect: Rect.fromLTWH(.2, .25, .6, .4),
                  ),
                ]
                : const [],
      ),
    ),
  );
  addTearDown(Get.reset);
  return controller;
}

void main() {
  for (final size in [const Size(375, 812), const Size(812, 375)]) {
    testWidgets('all navigation destinations work on $size before setup', (
      tester,
    ) async {
      viewport(tester, size);
      final controller = editor(ready: false);
      await tester.pumpWidget(
        const GetMaterialApp(home: ProjectEditorScreen()),
      );
      for (final label in ['Data', 'Design', 'Export', 'Master']) {
        await tester.tap(find.widgetWithText(NavigationDestination, label));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          controller.step.value.index,
        );
        expect(
          controller.step.value,
          {
            'Master': ProjectStep.images,
            'Data': ProjectStep.data,
            'Design': ProjectStep.design,
            'Export': ProjectStep.export,
          }[label],
        );
        expect(tester.takeException(), isNull, reason: label);
      }
    });
  }

  testWidgets(
    'dashboard keeps search and add beside each other and project text on one line',
    (tester) async {
      viewport(tester, const Size(375, 812));
      Get.put(DashboardController(DashboardRepository()));
      addTearDown(Get.reset);
      await tester.pumpWidget(const GetMaterialApp(home: DashboardScreen()));
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.byType(TextField)).dy,
        closeTo(tester.getCenter(find.byTooltip('Create new project')).dy, 1),
      );
      final title = find.text(
        'A very long project title that should stay on one line',
      );
      expect(tester.widget<Text>(title).maxLines, 1);
      expect(tester.getSize(find.byType(Card)).width, greaterThan(300));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('add row form uses imported columns and adds a generated page', (
    tester,
  ) async {
    viewport(tester, const Size(375, 812));
    final controller = editor();
    await tester.pumpWidget(const GetMaterialApp(home: ProjectEditorScreen()));
    await tester.tap(find.widgetWithText(NavigationDestination, 'Data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Row'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    final fields = find.descendant(of: sheet, matching: find.byType(TextField));
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), 'Ben');
    await tester.enterText(fields.at(1), 'Designer');
    await tester.tap(find.text('Add row'));
    await tester.pumpAndSettle();
    expect(controller.activeRows.length, 2);
    expect(controller.activeRows.last.values, {
      'Name': 'Ben',
      'Role': 'Designer',
    });
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'bottom categories expose subtools and control actual canvas zoom',
    (tester) async {
      viewport(tester, const Size(375, 812));
      final controller = editor();
      controller.setStep(ProjectStep.design);
      await tester.pumpWidget(
        const GetMaterialApp(home: ProjectEditorScreen()),
      );
      await tester.pumpAndSettle();
      final canvas = tester.getRect(
        find.byKey(const ValueKey('master-canvas')),
      );
      final viewportRect = tester.getRect(
        find.byKey(const ValueKey('canvas-viewport')),
      );
      expect(canvas.center.dx, closeTo(viewportRect.center.dx, .1));
      expect(canvas.center.dy, closeTo(viewportRect.center.dy, .1));
      final categoryScroll = find.descendant(
        of: find.byKey(const ValueKey('tool-categories')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('View'),
        200,
        scrollable: categoryScroll,
      );
      await tester.tap(find.text('View'));
      await tester.pump();
      await tester.tap(find.text('100%'));
      await tester.pump();
      await tester.tap(find.byTooltip('Zoom in'));
      await tester.pump();
      expect(controller.zoom.value, greaterThan(1));
      expect(
        controller.canvasTransform.value.getMaxScaleOnAxis(),
        controller.zoom.value,
      );
      await tester.tap(find.text('Fit'));
      await tester.pump();
      expect(controller.canvasTransform.value.isIdentity(), isTrue);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'canvas side resizes one dimension and corner resizes both with undo',
    (tester) async {
      viewport(tester, const Size(700, 600));
      final controller = editor();
      controller.selectElement('text');
      await tester.pumpWidget(
        const GetMaterialApp(home: Scaffold(body: CertificateCanvas())),
      );
      await tester.pump();
      var page = tester.getRect(find.byKey(const ValueKey('master-canvas')));
      final before = controller.selectedElement!.rect;
      await tester.dragFrom(
        Offset(
          page.left + page.width * before.left,
          page.top + page.height * before.center.dy,
        ),
        const Offset(35, 0),
      );
      await tester.pump();
      final side = controller.selectedElement!.rect;
      expect(side.left, greaterThan(before.left));
      expect(side.height, closeTo(before.height, .0001));
      controller.undo();
      await tester.pump();
      controller.selectElement('text');
      expect(controller.selectedElement!.rect, before);
      page = tester.getRect(find.byKey(const ValueKey('master-canvas')));
      await tester.dragFrom(
        Offset(
          page.left + page.width * before.right,
          page.top + page.height * before.bottom,
        ),
        const Offset(-35, -25),
      );
      await tester.pump();
      final corner = controller.selectedElement!.rect;
      expect(corner.width, lessThan(before.width));
      expect(corner.height, lessThan(before.height));
      expect(controller.zoom.value, 1);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'free crop side changes only width and corner changes both dimensions',
    (tester) async {
      viewport(tester, const Size(400, 600));
      final bitmap = await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawColor(Colors.blue, BlendMode.src);
        final picture = recorder.endRecording();
        final image = await picture.toImage(400, 200);
        picture.dispose();
        return image;
      });
      addTearDown(bitmap!.dispose);
      var crop = const CropData();
      await tester.pumpWidget(
        GetMaterialApp(
          home: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder:
                    (context, setState) => ImageCropEditor(
                      background: BackgroundImageModel(
                        id: 'image',
                        name: 'Image',
                        crop: crop,
                      ),
                      image: bitmap,
                      onChanged: (value) => setState(() => crop = value),
                    ),
              ),
            ),
          ),
        ),
      );
      final rect = tester.getRect(find.byType(ImageCropEditor));
      // 24 px inset keeps all handles inside the touch area.
      await tester.dragFrom(
        rect.centerLeft + const Offset(24, 0),
        const Offset(50, 0),
      );
      await tester.pump();
      expect(crop.left, greaterThan(0));
      expect(crop.top, 0);
      expect(crop.bottom, 1);
      final imageWidth = rect.width - 48;
      final imageHeight = imageWidth / 2;
      await tester.dragFrom(
        Offset(rect.right - 24, rect.center.dy + imageHeight / 2),
        const Offset(-40, -30),
      );
      await tester.pump();
      expect(crop.right, lessThan(1));
      expect(crop.bottom, lessThan(1));
      expect(tester.takeException(), isNull);
    },
  );
}
