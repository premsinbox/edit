import 'dart:io';

import 'package:bulk_certificate_editor/data/database/app_database.dart';
import 'package:bulk_certificate_editor/data/repositories/project_repository.dart';
import 'package:bulk_certificate_editor/domain/entities/project.dart';
import 'package:bulk_certificate_editor/features/editor/project_flow_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late AppDatabase database;
  late ProjectFlowController controller;

  setUp(() async {
    Get.testMode = true;
    directory = await Directory.systemTemp.createTemp('bulk-image-history-');
    database = AppDatabase.memory();
    Get.put<ProjectRepository>(ProjectRepository(database, directory));
    controller = Get.put(ProjectFlowController());
    controller.open(
      Project(id: 'project', name: 'Awards')
        ..rows = [
          Recipient(id: 'ada', cells: {'Name': 'Ada'}),
          Recipient(id: 'grace', cells: {'Name': 'Grace'}),
        ]
        ..layers = [LayerModel(id: 'name', text: '{Name}')],
    );
  });

  tearDown(() async {
    Get.delete<ProjectFlowController>(force: true);
    await controller.flush();
    Get.reset();
    await database.close();
    await directory.delete(recursive: true);
  });

  test(
    'undo and redo restore a page edit without changing another recipient',
    () {
      controller.pageOnly.value = true;
      controller.saveLayer(
        controller.visibleLayers.single.copy()..text = 'Ada only',
      );
      expect(controller.p.layersFor('ada').single.text, 'Ada only');
      expect(controller.p.layersFor('grace').single.text, '{Name}');

      controller.undo();
      expect(controller.p.layersFor('ada').single.text, '{Name}');
      expect(controller.p.overrides, isEmpty);
      controller.redo();
      expect(controller.p.layersFor('ada').single.text, 'Ada only');
      expect(controller.p.layersFor('grace').single.text, '{Name}');
    },
  );

  test('a fresh edit after undo clears the redo branch', () {
    controller.saveLayer(
      controller.visibleLayers.single.copy()..text = 'First',
    );
    controller.undo();
    controller.saveLayer(
      controller.visibleLayers.single.copy()..text = 'Second',
    );
    controller.redo();
    expect(controller.p.layers.single.text, 'Second');
  });

  test('a master field edit does not copy the current page override', () {
    final masterX = controller.p.layers.single.x;
    controller.pageOnly.value = true;
    controller.saveLayer(controller.visibleLayers.single.copy()..x = .7);
    controller.pageOnly.value = false;

    controller.saveLayer(
      controller.visibleLayers.single.copy()..text = 'Shared greeting',
    );
    expect(controller.p.layers.single.x, masterX);
    expect(controller.p.layersFor('grace').single.x, masterX);
    expect(controller.p.layersFor('ada').single.x, .7);
    expect(controller.p.layersFor('ada').single.text, 'Shared greeting');
    expect(controller.p.layersFor('grace').single.text, 'Shared greeting');
  });

  test(
    'promote applies an override globally and undo restores its isolation',
    () {
      controller.pageOnly.value = true;
      controller.saveLayer(
        controller.visibleLayers.single.copy()..text = 'Shared',
      );
      controller.promote(controller.visibleLayers.single);
      expect(controller.p.layersFor('grace').single.text, 'Shared');
      expect(
        controller.p.overrides.values.every((diff) => diff.isEmpty),
        isTrue,
      );

      controller.undo();
      expect(controller.p.layersFor('ada').single.text, 'Shared');
      expect(controller.p.layersFor('grace').single.text, '{Name}');
    },
  );

  test('flush queues snapshots and persists the latest edit', () async {
    controller.saveLayer(
      controller.visibleLayers.single.copy()..text = 'First',
    );
    final firstWrite = controller.flush();
    controller.saveLayer(
      controller.visibleLayers.single.copy()..text = 'Latest',
    );
    await Future.wait([firstWrite, controller.flush()]);

    final stored = await Get.find<ProjectRepository>().all();
    expect(stored.single.layers.single.text, 'Latest');
  });
}
