import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:bulk_certificate_editor/bloc/crop/crop_controller.dart';
import 'package:bulk_certificate_editor/bloc/data_import/data_import_controller.dart';
import 'package:bulk_certificate_editor/bloc/project/project_controller.dart';
import 'package:bulk_certificate_editor/data/models/background_image_model.dart';
import 'package:bulk_certificate_editor/data/models/certificate_project.dart';
import 'package:bulk_certificate_editor/data/models/certificate_element.dart';
import 'package:bulk_certificate_editor/data/models/certificate_row.dart';
import 'package:bulk_certificate_editor/ui/editor/image_layer_crop_screen.dart';
import 'package:bulk_certificate_editor/ui/widgets/canvas/image_crop_editor.dart';
import 'package:bulk_certificate_editor/data/models/imported_sheet.dart';
import 'package:bulk_certificate_editor/ui/editor/steps/backgrounds_step.dart';
import 'package:bulk_certificate_editor/ui/editor/steps/data_step.dart';
import 'package:bulk_certificate_editor/ui/editor/steps/design_step.dart';

import 'bulk_workflow_test.dart' show MemoryRepository;

void main() {
  for (final size in [const Size(375, 812), const Size(812, 375)]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('editor fits $size at text scale $scale', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final controller = Get.put(
          ProjectController(
            repository: MemoryRepository(),
            initialProject: CertificateProject.empty().copyWith(
              backgrounds: const [
                BackgroundImageModel(id: 'master', name: 'Master'),
              ],
            ),
          ),
        );
        Get.put(DataImportController(controller));
        Get.put(CropController(controller));
        addTearDown(Get.reset);
        controller.workbook.value = const ImportedWorkbook(
          sheets: [
            ImportedSheet(
              name: 'People',
              rows: [
                ['Name'],
                ['Ada'],
                ['Ben'],
              ],
            ),
          ],
        );
        controller.commitWorkbook();
        await tester.pump(const Duration(seconds: 1));
        final previewKey = GlobalKey();
        for (final step in [
          const DesignStep(),
          const DataStep(),
          const BackgroundsStep(),
        ]) {
          await tester.pumpWidget(
            GetMaterialApp(
              theme: ThemeData(useMaterial3: true),
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: TextScaler.linear(scale),
                ),
                child: RepaintBoundary(
                  key: previewKey,
                  child: Scaffold(body: step),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 100));
          final error = tester.takeException();
          if (error is FlutterError) debugPrint(error.toStringDeep());
          expect(error, isNull, reason: '$step at $size/$scale');
          if (size.width == 375 && scale == 1 && step is DesignStep) {
            await tester.runAsync(() async {
              final boundary =
                  previewKey.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await boundary.toImage(pixelRatio: 1);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final file = File('build/qa/design-phone.png');
              await file.parent.create(recursive: true);
              await file.writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
        }
        // Preview selected headers, including the import controls on narrow screens.
        controller.workbook.value = const ImportedWorkbook(
          sheets: [
            ImportedSheet(
              name: 'people.xlsx • A very long worksheet name',
              rows: [
                ['Name'],
                ['Ada'],
              ],
            ),
            ImportedSheet(
              name: 'more.csv',
              rows: [
                ['Name'],
                ['Ben'],
              ],
            ),
          ],
        );
        await tester.pumpWidget(
          GetMaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(scale),
              ),
              child: const Scaffold(body: DataStep()),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  }
  testWidgets(
    'crop image controls edit this page, then apply its crop to all pages',
    (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final editor = Get.put(
        ProjectController(
          repository: MemoryRepository(),
          initialProject: CertificateProject.empty().copyWith(
            rows: const [
              CertificateRow(values: {'Name': 'Ada'}),
              CertificateRow(values: {'Name': 'Ben'}),
            ],
            masterElements: const [
              CertificateElement(
                id: 'logo',
                type: CertificateElementType.image,
                template: 'Logo',
                assetPath: 'logo.png',
                rect: Rect.fromLTWH(.1, .1, .4, .4),
              ),
            ],
          ),
        ),
      );
      addTearDown(Get.reset);
      editor.selectElement('logo');
      final bitmap = await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawRect(
          const Rect.fromLTWH(0, 0, 20, 10),
          Paint()..color = Colors.blue,
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(20, 10);
        picture.dispose();
        return image;
      });
      editor.images['logo.png'] = bitmap!;
      addTearDown(bitmap.dispose);
      await tester.pumpWidget(
        const GetMaterialApp(home: ImageLayerCropScreen()),
      );
      await tester.pump();
      await tester.tap(find.text('This page'));
      await tester.pump();
      expect(editor.scope.value, EditScope.thisPageOnly);
      final rect = tester.getRect(find.byType(ImageCropEditor));
      await tester.dragFrom(
        rect.centerRight - const Offset(2, 0),
        const Offset(-60, 0),
      );
      await tester.pump();
      final crop = editor.selectedElement!.crop;
      expect(crop.right, lessThan(1));
      expect(editor.value.masterElements.single.crop.right, 1);
      await tester.ensureVisible(find.text('Apply crop to all pages'));
      await tester.tap(find.text('Apply crop to all pages'));
      await tester.pump();
      expect(editor.value.masterElements.single.crop.right, crop.right);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
