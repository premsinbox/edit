import 'dart:io';

import 'package:bulk_certificate_editor/data/database/app_database.dart';
import 'package:bulk_certificate_editor/data/repositories/project_repository.dart';
import 'package:bulk_certificate_editor/domain/entities/project.dart';
import 'package:flutter_test/flutter_test.dart';

Project savedProject() =>
    Project(id: 'project-1', name: 'Awards')
      ..images = [BackgroundAsset(id: 'background', path: '/template.png')]
      ..headers = ['Name']
      ..rows = [
        Recipient(id: 'ada', cells: {'Name': 'Ada'}),
      ]
      ..layers = [LayerModel(id: 'name', text: '{Name}')]
      ..overrides = {
        'ada': {
          'name': {'x': .7},
        },
      };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late AppDatabase database;
  late ProjectRepository repository;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('bulk-image-repository-');
    database = AppDatabase.memory();
    repository = ProjectRepository(database, directory);
  });
  tearDown(() async {
    await database.close();
    await directory.delete(recursive: true);
  });

  test(
    'save persists full payload and normalized rows; repeated save replaces children',
    () async {
      final project = savedProject();
      await repository.save(project);
      expect((await repository.all()).single.toJson(), project.toJson());
      for (final table in [
        'projects',
        'images',
        'recipients',
        'layers',
        'overrides',
      ]) {
        final result =
            await database
                .customSelect('SELECT COUNT(*) AS n FROM $table')
                .getSingle();
        expect(result.read<int>('n'), 1, reason: table);
      }

      project.rows.clear();
      project.overrides.clear();
      await repository.save(project);
      final loaded = (await repository.all()).single;
      expect(loaded.rows, isEmpty);
      expect(loaded.overrides, isEmpty);
      for (final table in ['recipients', 'overrides']) {
        final result =
            await database
                .customSelect('SELECT COUNT(*) AS n FROM $table')
                .getSingle();
        expect(result.read<int>('n'), 0, reason: table);
      }
    },
  );

  test(
    'a failed child write rolls the complete save transaction back',
    () async {
      final project = savedProject();
      await repository.save(project);
      final before = project.toJson();
      project.name = 'Should not persist';
      project.layers.add(LayerModel(id: 'name', text: 'Duplicate primary key'));

      await expectLater(repository.save(project), throwsA(isA<Exception>()));
      expect((await repository.all()).single.toJson(), before);
      final result =
          await database
              .customSelect('SELECT COUNT(*) AS n FROM layers')
              .getSingle();
      expect(result.read<int>('n'), 1);
    },
  );

  test(
    'batched saves cross chunk boundaries and roll back later chunk failure',
    () async {
      final project =
          savedProject()
            ..rows = List.generate(
              451,
              (i) => Recipient(id: 'row-$i', cells: {'Name': 'Recipient $i'}),
            );
      await repository.save(project);
      expect((await repository.all()).single.toJson(), project.toJson());
      final before = project.toJson();
      project.name = 'Invalid batch';
      project.rows.add(
        Recipient(id: 'row-0', cells: {'Name': 'Duplicate in final chunk'}),
      );
      await expectLater(repository.save(project), throwsA(isA<Exception>()));
      expect((await repository.all()).single.toJson(), before);
    },
  );

  test('file database survives closing and reopening', () async {
    await database.close();
    final file = File('${directory.path}/projects.sqlite');
    database = AppDatabase(file);
    repository = ProjectRepository(database, directory);
    final project = savedProject();
    await repository.save(project);
    await database.close();

    database = AppDatabase(file);
    repository = ProjectRepository(database, directory);
    expect((await repository.all()).single.toJson(), project.toJson());
  });

  test('remove deletes the project and all normalized children', () async {
    await repository.save(savedProject());
    await repository.remove('project-1');
    expect(await repository.all(), isEmpty);
    for (final table in ['images', 'recipients', 'layers', 'overrides']) {
      final result =
          await database
              .customSelect('SELECT COUNT(*) AS n FROM $table')
              .getSingle();
      expect(result.read<int>('n'), 0, reason: table);
    }
  });

  test(
    'backup and restore copy local assets and preserve recipient overrides',
    () async {
      final background = File('${directory.path}/template.png');
      final overlay = File('${directory.path}/overlay.png');
      await background.writeAsBytes([1, 2, 3]);
      await overlay.writeAsBytes([4, 5, 6]);
      final project = savedProject();
      project.images.single.path = background.path;
      project.changeLayer(
        LayerModel(id: 'photo', type: 'image', path: background.path),
        null,
      );
      project.changeLayer(
        project.layersFor('ada').last.copy()..path = overlay.path,
        'ada',
      );
      final backupPath = await repository.backup(project);
      await background.delete();
      await overlay.delete();

      final restored = await repository.restore(backupPath);
      expect(restored.id, isNot(project.id));
      expect(restored.rows.single.id, 'ada');
      expect(await File(restored.images.single.path).readAsBytes(), [1, 2, 3]);
      expect(await File(restored.layers.last.path).readAsBytes(), [1, 2, 3]);
      expect(await File(restored.layersFor('ada').last.path).readAsBytes(), [
        4,
        5,
        6,
      ]);
      expect((await repository.all()).single.toJson(), restored.toJson());
    },
  );
}
