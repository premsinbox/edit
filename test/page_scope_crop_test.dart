import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:bulk_certificate_editor/bloc/crop/crop_controller.dart';
import 'package:bulk_certificate_editor/bloc/project/project_controller.dart';
import 'package:bulk_certificate_editor/data/models/background_image_model.dart';
import 'package:bulk_certificate_editor/data/models/certificate_element.dart';
import 'package:bulk_certificate_editor/data/models/certificate_project.dart';
import 'package:bulk_certificate_editor/data/models/certificate_row.dart';
import 'package:bulk_certificate_editor/data/models/crop_data.dart';
import 'package:bulk_certificate_editor/data/models/export_options.dart';
import 'package:bulk_certificate_editor/render/certificate_painter.dart';
import 'package:bulk_certificate_editor/render/export_engine.dart';

import 'bulk_workflow_test.dart' show MemoryRepository;

class ImageRepository extends MemoryRepository {
  @override
  Future<File> copyAsset(String projectId, File source) async => source;
}

CertificateProject project() => CertificateProject.empty().copyWith(
  backgrounds: const [
    BackgroundImageModel(id: 'master', name: 'Master', path: 'master.png'),
    BackgroundImageModel(id: 'other', name: 'Other', path: 'other.png'),
  ],
  rows: const [
    CertificateRow(values: {'Name': 'Ada'}),
    CertificateRow(values: {'Name': 'Ben'}),
    CertificateRow(values: {'Name': 'Cara'}),
  ],
);

ProjectController controller() {
  final controller = ProjectController(
    repository: ImageRepository(),
    initialProject: project(),
  );
  controller.onInit();
  addTearDown(controller.onClose);
  return controller;
}

const leftHalf = CropData(right: .5, aspectLabel: 'Free');
const rightHalf = CropData(left: .5, aspectLabel: 'Free');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'independent text and images stay on one page; shared layers appear everywhere',
    () async {
      final directory = await Directory.systemTemp.createTemp('scoped-artwork');
      addTearDown(() => directory.delete(recursive: true));
      final source = File('${directory.path}/logo.png');
      await source.writeAsBytes(img.encodePng(img.Image(width: 8, height: 8)));
      final editor = controller();
      editor.selectPage(1);
      editor.scope.value = EditScope.thisPageOnly;
      editor.addText('For Ben only');
      await editor.addImageFromFile(source);
      expect(editor.value.masterElements, isEmpty);
      expect(CertificatePainter.elementsForPage(editor.value, 0), isEmpty);
      expect(
        CertificatePainter.elementsForPage(
          editor.value,
          1,
        ).map((element) => element.type),
        [CertificateElementType.text, CertificateElementType.image],
      );
      expect(CertificatePainter.elementsForPage(editor.value, 2), isEmpty);
      editor.promoteSelectedToMaster();
      for (var page = 0; page < 3; page++) {
        expect(
          CertificatePainter.elementsForPage(editor.value, page)
              .where((element) => element.type == CertificateElementType.image)
              .length,
          1,
        );
      }
      editor.addText('Shared note');
      expect(
        editor.value.masterElements
            .where((element) => element.template == 'Shared note')
            .length,
        1,
      );
    },
  );

  test(
    'page background crop does not change the master; crop-all updates every page',
    () {
      final editor = controller();
      final crop = CropController(editor);
      editor.selectPage(1);
      editor.scope.value = EditScope.thisPageOnly;
      crop.updateCrop(editor.backgroundForSelectedPage!, rightHalf);
      expect(editor.value.backgrounds.first.crop.left, 0);
      expect(editor.value.pageBackgroundOverrides.keys, [1]);
      expect(editor.backgroundForSelectedPage!.crop.left, .5);
      editor.selectPage(0);
      expect(editor.backgroundForSelectedPage!.crop.left, 0);
      editor.selectPage(1);
      editor.applyBackgroundToAll(editor.backgroundForSelectedPage!);
      expect(editor.scope.value, EditScope.thisPageOnly);
      for (var page = 0; page < 3; page++) {
        editor.selectPage(page);
        expect(editor.backgroundForSelectedPage!.crop.left, .5);
      }
      editor.undo();
      editor.selectPage(0);
      expect(editor.backgroundForSelectedPage!.crop.left, 0);
      editor.selectPage(1);
      expect(editor.backgroundForSelectedPage!.crop.left, .5);
      editor.redo();
      expect(editor.value.backgrounds.last.crop.left, .5);
    },
  );

  test(
    'different background selection, crop persistence and reset are page-specific',
    () {
      final editor = controller();
      editor.selectPage(2);
      editor.scope.value = EditScope.thisPageOnly;
      editor.selectBackground('other');
      editor.updateBackground(
        editor.backgroundForSelectedPage!.copyWith(crop: leftHalf),
      );
      final saved = CertificateProject.fromJson(
        projectJson: editor.value.toProjectJson(),
        dataJson: editor.value.toDataJson(),
      );
      expect(saved.pageBackgroundOverrides[2]!.id, 'other');
      expect(saved.pageBackgroundOverrides[2]!.crop.right, .5);
      expect(saved.backgrounds.first.id, 'master');
      editor.toggleSkipRow(0, true);
      expect(editor.value.pageBackgroundOverrides[1]!.id, 'other');
      editor.selectPage(1);
      editor.resetPageBackground();
      expect(editor.backgroundForSelectedPage!.id, 'master');
      expect(editor.value.pageBackgroundOverrides, isEmpty);
    },
  );

  test('layer crop-all preserves other pages artwork and placement', () {
    final editor = controller();
    const image = CertificateElement(
      id: 'logo',
      type: CertificateElementType.image,
      template: 'Logo',
      assetPath: 'a.png',
      rect: Rect.fromLTWH(.1, .1, .3, .3),
    );
    editor.project.value = editor.value.copyWith(
      masterElements: [image],
      pageOverrides: {
        2: {
          'logo': image.copyWith(
            assetPath: 'b.png',
            rect: const Rect.fromLTWH(.2, .2, .4, .4),
          ),
        },
      },
    );
    editor.scope.value = EditScope.thisPageOnly;
    editor.selectPage(1);
    editor.selectElement('logo');
    editor.updateSelected((element) => element.copyWith(crop: rightHalf));
    expect(
      CertificatePainter.elementsForPage(editor.value, 0).single.crop.left,
      0,
    );
    editor.applySelectedCropToAll();
    for (var page = 0; page < 3; page++) {
      expect(
        CertificatePainter.elementsForPage(editor.value, page).single.crop.left,
        .5,
      );
    }
    expect(
      CertificatePainter.elementsForPage(editor.value, 2).single.assetPath,
      'b.png',
    );
    expect(
      CertificatePainter.elementsForPage(editor.value, 2).single.rect.left,
      .2,
    );
    final restored = CertificateProject.fromJson(
      projectJson: editor.value.toProjectJson(),
      dataJson: editor.value.toDataJson(),
    );
    expect(restored.masterElements.single.crop.left, .5);
    expect(restored.pageOverrides[2]!['logo']!.crop.left, .5);
  });

  test(
    'export renders page background crops and layer crops using the saved source region',
    () async {
      final directory = await Directory.systemTemp.createTemp('crop-export');
      addTearDown(() => directory.delete(recursive: true));
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => directory.path);
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 10, 10),
        Paint()..color = const Color(0xFFFF0000),
      );
      canvas.drawRect(
        const Rect.fromLTWH(10, 0, 10, 10),
        Paint()..color = const Color(0xFF0000FF),
      );
      final picture = recorder.endRecording();
      final bitmap = await picture.toImage(20, 10);
      addTearDown(bitmap.dispose);
      addTearDown(picture.dispose);
      final value = project().copyWith(
        pageSize: const Size(40, 20),
        pageBackgroundOverrides: const {
          0: BackgroundImageModel(
            id: 'master',
            name: 'Master',
            path: 'master.png',
            crop: leftHalf,
          ),
          1: BackgroundImageModel(
            id: 'master',
            name: 'Master',
            path: 'master.png',
            crop: rightHalf,
          ),
        },
        masterElements: const [
          CertificateElement(
            id: 'image',
            type: CertificateElementType.image,
            template: 'Logo',
            assetPath: 'logo.png',
            crop: rightHalf,
            boxFit: 'fill',
            rect: Rect.fromLTWH(.5, 0, .5, 1),
          ),
        ],
      );
      final result = await ExportEngine(
        project: value,
        images: {'master.png': bitmap, 'logo.png': bitmap},
      ).export(
        options: const ExportOptions(dpi: 150),
        pageIndexes: [0, 1],
        onProgress: (_) {},
      );
      expect(result.failures, isEmpty);
      expect(result.createdFiles.length, 2);
      final first = img.decodePng(await result.createdFiles[0].readAsBytes())!;
      final second = img.decodePng(await result.createdFiles[1].readAsBytes())!;
      expect(first.getPixel(5, 10).r, 255);
      expect(first.getPixel(5, 10).b, 0);
      expect(second.getPixel(5, 10).b, 255);
      expect(first.getPixel(30, 10).b, 255);
      expect(second.getPixel(30, 10).b, 255);
    },
  );
}
