import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:bulk_certificate_editor/data/services/app_settings.dart';
import 'package:bulk_certificate_editor/core/utils/font_catalog.dart';
import 'package:bulk_certificate_editor/data/database/app_database.dart';
import 'package:bulk_certificate_editor/data/repositories/project_repository.dart';
import 'package:bulk_certificate_editor/domain/entities/project.dart';
import 'package:bulk_certificate_editor/features/editor/project_flow_controller.dart';
import 'package:bulk_certificate_editor/features/editor/editor_controller.dart';
import 'package:bulk_certificate_editor/features/crop/crop_controller.dart';
import 'package:bulk_certificate_editor/features/dashboard/dashboard_controller.dart';
import 'package:bulk_certificate_editor/features/preview/preview_controller.dart';
import 'package:bulk_certificate_editor/features/data_sheet/data_sheet_controller.dart';

class FailingRepository extends ProjectRepository {
  FailingRepository(super.db, super.root);
  bool fail = true;
  bool alwaysFail = false;
  @override
  Future<void> save(Project project) async {
    if (fail || alwaysFail) {
      fail = false;
      throw const FileSystemException('disk full');
    }
    await super.save(project);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late AppDatabase db;
  late ProjectFlowController flow;
  setUp(() async {
    Get.testMode = true;
    root = await Directory.systemTemp.createTemp('bulk-audit-');
    db = AppDatabase.memory();
    Get.put(ProjectRepository(db, root));
    flow = Get.put(ProjectFlowController());
    flow.open(
      Project(id: 'p', name: 'Awards')
        ..step = 2
        ..completed = 4
        ..headers = ['Name']
        ..images = [
          BackgroundAsset(
            id: 'original',
            path: '/original.png',
            width: 1200,
            height: 850,
            crop: [.1, .2, .5, .5],
            cropMode: 'Custom',
          ),
        ]
        ..rows = [
          Recipient(id: 'a', cells: {'Name': 'Ada'}),
          Recipient(id: 'b', cells: {'Name': 'Grace'}),
          Recipient(id: 'c', cells: {'Name': 'Linus'}),
        ]
        ..layers = [
          LayerModel(id: 'title', text: '{Name}', size: 96, w: .2, h: .1),
          LayerModel(id: 'other', text: 'Other'),
        ],
    );
  });
  tearDown(() async {
    await flow.flush();
    Get.reset();
    await db.close();
    await root.delete(recursive: true);
  });
  test('rapid IDs are unique without waiting for the system clock', () {
    expect(List.generate(10000, (_) => newId()).toSet(), hasLength(10000));
  });
  test(
    'stored progress and invalid canvas ratios normalize before rendering',
    () {
      final json =
          flow.p.toJson()
            ..['step'] = 99
            ..['completed'] = -2
            ..['ratio'] = 0;
      final project = Project.fromJson(json);
      expect(project.step, 4);
      expect(project.completed, 4);
      expect(project.ratio, greaterThan(0));
    },
  );
  test('undo and redo preserve current screen progress', () {
    flow.change(() => flow.p.name = 'Changed');
    flow.p.step = 4;
    flow.undo();
    expect(flow.p.name, 'Awards');
    expect(flow.p.step, 4);
    expect(flow.p.completed, 4);
    flow.redo();
    expect(flow.p.name, 'Changed');
    expect(flow.p.step, 4);
  });
  test('recipient focus follows ID when rows ahead are removed or skipped', () {
    flow.page.value = 2;
    flow.selectedPages.addAll(['a', 'b', 'c']);
    flow.change(() => flow.p.rows.first.enabled = false);
    expect(flow.recipient?.id, 'c');
    expect(flow.page.value, 1);
    expect(flow.selectedPages, {'b', 'c'});
    flow.change(() => flow.p.rows.removeAt(1));
    expect(flow.recipient?.id, 'c');
    expect(flow.page.value, 0);
    expect(flow.selectedPages, {'c'});
  });
  test('empty recipients clear page scope and undo restores valid focus', () {
    flow.pageOnly.value = true;
    flow.change(() {
      for (final row in flow.p.rows) {
        row.enabled = false;
      }
    });
    expect(flow.pageOnly.value, isFalse);
    expect(flow.page.value, 0);
    flow.undo();
    expect(flow.recipient, isNotNull);
  });
  test('deleting a row removes its filename and undo restores it', () {
    final data = Get.put(DataSheetController());
    flow.p.customFilenames['a'] = 'Ada certificate';
    data.deleteRow(flow.p.rows.first);
    expect(flow.p.customFilenames, isEmpty);
    flow.undo();
    expect(flow.p.customFilenames['a'], 'Ada certificate');
  });
  test(
    'adding more backgrounds never resets old crops or the canvas ratio',
    () {
      final crop = Get.put(CropController());
      final ratio = flow.p.ratio;
      crop.appendImages([
        BackgroundAsset(id: 'new', path: '/new.png', width: 850, height: 1200),
      ]);
      expect(flow.p.images.first.crop, [.1, .2, .5, .5]);
      expect(flow.p.images.first.cropMode, 'Custom');
      expect(flow.p.ratio, ratio);
      expect(crop.image?.id, 'new');
      flow.undo();
      expect(flow.p.images, hasLength(1));
    },
  );
  test('first image import sets the canvas ratio in one undoable change', () {
    flow.p.images.clear();
    final crop = Get.put(CropController());
    crop.appendImages([
      BackgroundAsset(
        id: 'portrait',
        path: '/portrait.png',
        width: 600,
        height: 1200,
      ),
    ]);
    expect(flow.p.ratio, .5);
    flow.undo();
    expect(flow.p.images, isEmpty);
  });
  test('preview warnings include page overrides and whitespace-only data', () {
    final preview = Get.put(PreviewController());
    flow.p.overrides['a'] = {
      'title': {'text': '{Missing}'},
    };
    expect(preview.warning(flow.p.rows[0]), isTrue);
    expect(preview.warning(flow.p.rows[1]), isFalse);
    flow.p.rows[1].cells['Name'] = '  ';
    expect(preview.warning(flow.p.rows[1]), isTrue);
  });
  test('skipped recipients cannot enter the preview export selection', () {
    final preview = Get.put(PreviewController());
    final row = flow.p.rows.first..enabled = false;
    preview.toggle(row);
    expect(flow.selectedPages, isEmpty);
  });
  test(
    'layer ordering changes order without baking fitted text dimensions',
    () {
      final editor = Get.put(EditorController());
      final original = flow.p.layers.first.toJson();
      editor.select(flow.p.layers.first);
      expect(editor.selectedLayer.value!.w, isNot(original['w']));
      editor.order(true);
      expect(flow.p.layers.last.id, 'title');
      expect(flow.p.layers.last.toJson(), original);
    },
  );
  test(
    'pending editor operations expire on page scope or document replacement',
    () {
      final editor = Get.put(EditorController());
      var valid = editor.captureContext();
      flow.page.value = 1;
      expect(valid(), isFalse);
      valid = editor.captureContext();
      flow.pageOnly.value = true;
      expect(valid(), isFalse);
      valid = editor.captureContext();
      flow.open(Project.fromJson(flow.p.toJson()));
      expect(valid(), isFalse);
    },
  );
  test('restoring a backup preserves the existing project name', () async {
    await Get.find<ProjectRepository>().save(flow.p);
    final backup = await Get.find<ProjectRepository>().backup(flow.p);
    final restored = await Get.find<ProjectRepository>().restore(backup);
    expect(restored.name, 'Awards (2)');
    final all = await Get.find<ProjectRepository>().all();
    expect(all.firstWhere((p) => p.id == 'p').name, 'Awards');
  });
  test(
    'failed autosave remains retryable and clean flush does not rethrow an old failure',
    () async {
      Get.delete<ProjectFlowController>(force: true);
      Get.replace<ProjectRepository>(FailingRepository(db, root));
      flow = Get.put(ProjectFlowController())
        ..open(Project(id: 'retry', name: 'Retry'));
      flow.change(() => flow.p.name = 'Keep this edit');
      await flow.flush();
      await flow.flush();
      expect(
        (await Get.find<ProjectRepository>().all()).single.name,
        'Keep this edit',
      );
      await flow.flush();
    },
  );
  test(
    'image decoding finishing after a project switch cannot insert into that project',
    () async {
      final image = img.Image(width: 16, height: 8);
      final file = await File(
        '${root.path}/image.png',
      ).writeAsBytes(img.encodePng(image));
      final editor = Get.put(EditorController());
      final pending = editor.insertImage(file.path);
      flow.open(Project(id: 'next', name: 'Next project'));
      await pending;
      expect(flow.p.layers, isEmpty);
    },
  );
  test(
    'settings UI persistence reports storage failure without an unhandled future',
    () async {
      final path = '${root.path}/not-a-directory';
      await File(path).writeAsString('existing user file');
      final settings = AppSettings(Directory(path));
      await settings.persist();
      expect(await File(path).readAsString(), 'existing user file');
    },
  );

  test(
    'a failed save cannot discard edits when opening another project',
    () async {
      Get.delete<ProjectFlowController>(force: true);
      final repository = FailingRepository(db, root)..alwaysFail = true;
      Get.replace<ProjectRepository>(repository);
      flow = Get.put(ProjectFlowController())
        ..open(Project(id: 'unsaved', name: 'Working project'));
      flow.change(() => flow.p.name = 'Unsaved edit');
      final dashboard = Get.put(DashboardController());
      await dashboard.open(Project(id: 'next', name: 'Another project'));
      expect(flow.p.id, 'unsaved');
      expect(flow.p.name, 'Unsaved edit');
      expect(flow.hasUnsavedChanges, isTrue);
      repository.alwaysFail = false;
      await flow.flush();
      expect(flow.hasUnsavedChanges, isFalse);
      expect((await repository.all()).single.name, 'Unsaved edit');
    },
  );

  test(
    'font import protects a bundled family and existing font file',
    () async {
      final old = Map<String, String>.of(FontCatalog.imported);
      try {
        final dir = await Directory('${root.path}/fonts').create();
        final source = File('${root.path}/Inter.ttf');
        final bytes = await rootBundle.load('assets/fonts/Inter.ttf');
        await source.writeAsBytes(bytes.buffer.asUint8List());
        final existing = File('${dir.path}/Inter (2).ttf');
        await existing.writeAsBytes([1, 2, 3]);
        final name = await FontCatalog.importFont(source.path, directory: dir);
        expect(name, 'Inter (3)');
        expect(await existing.readAsBytes(), [1, 2, 3]);
        expect(FontCatalog.imported[name], '${dir.path}/Inter (3).ttf');
      } finally {
        FontCatalog.imported
          ..clear()
          ..addAll(old);
      }
    },
  );
}
