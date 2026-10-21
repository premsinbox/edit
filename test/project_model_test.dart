import 'dart:convert';

import 'package:bulk_certificate_editor/domain/entities/project.dart';
import 'package:flutter_test/flutter_test.dart';

Project sampleProject() =>
    Project(id: 'project-1', name: 'Awards')
      ..headers = ['Name']
      ..rows = [
        Recipient(id: 'ada', cells: {'Name': 'Ada'}),
        Recipient(id: 'grace', cells: {'Name': 'Grace'}),
      ]
      ..layers = [LayerModel(id: 'name', text: '{Name}', x: .2)];

void main() {
  group('Recipient overrides', () {
    test('follow a stable recipient ID after reordering or disabling rows', () {
      final project = sampleProject();
      project.changeLayer(project.layers.single.copy()..x = .7, 'ada');
      project.rows = project.rows.reversed.toList();
      project.rows.first.enabled = false;

      expect(project.activeRows.single.id, 'ada');
      expect(project.layersFor('ada').single.x, .7);
      expect(project.layersFor('grace').single.x, .2);
      expect(project.layers.single.x, .2);
      expect(project.overrides['ada']!['name'], {'x': .7});
    });

    test('global edits propagate only to properties without an override', () {
      final project = sampleProject();
      project.changeLayer(project.layers.single.copy()..x = .7, 'ada');
      project.changeLayer(
        project.layers.single.copy()
          ..x = .4
          ..text = 'Hello {Name}'
          ..bold = true,
        null,
      );

      final ada = project.layersFor('ada').single;
      final grace = project.layersFor('grace').single;
      expect(ada.x, .7);
      expect(grace.x, .4);
      expect(ada.text, 'Hello {Name}');
      expect(ada.bold, isTrue);
      expect(grace.bold, isTrue);
    });

    test('page additions and deletion tombstones stay isolated', () {
      final project = sampleProject();
      project.changeLayer(LayerModel(id: 'note', text: 'For Ada'), 'ada');
      project.deleteLayer('name', 'ada');
      expect(project.layersFor('ada').map((layer) => layer.id), ['note']);
      expect(project.layersFor('grace').map((layer) => layer.id), ['name']);
      expect(project.layers.map((layer) => layer.id), ['name']);

      project.deleteLayer('name', null);
      expect(project.layers, isEmpty);
      expect(project.overrides['ada']!.containsKey('name'), isFalse);
    });

    test(
      'resolved layers can be edited without mutating stored source data',
      () {
        final project = sampleProject();
        project.changeLayer(project.layers.single.copy()..x = .7, 'ada');
        final resolved = project.layersFor('ada').single;
        resolved.x = .9;
        expect(project.layersFor('ada').single.x, .7);
        expect(project.layers.single.x, .2);
      },
    );

    test(
      'JSON round trip preserves tombstones, page additions and disabled rows',
      () {
        final project = sampleProject();
        project.rows.last.enabled = false;
        project.changeLayer(LayerModel(id: 'note', text: 'For Ada'), 'ada');
        project.deleteLayer('name', 'ada');
        final restored = Project.fromJson(
          jsonDecode(jsonEncode(project.toJson())),
        );

        expect(restored.toJson(), project.toJson());
        expect(restored.layersFor('ada').single.text, 'For Ada');
        expect(restored.activeRows.map((row) => row.id), ['ada']);
      },
    );
  });
}
