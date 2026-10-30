import 'dart:math' as math;
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:bulk_certificate_editor/domain/entities/project.dart';
import 'package:bulk_certificate_editor/domain/entities/element_geometry.dart';

void closePoint(Offset actual, Offset expected) {
  expect(actual.dx, closeTo(expected.dx, 1e-7));
  expect(actual.dy, closeTo(expected.dy, 1e-7));
}

void main() {
  test(
    'image edge handles scale actual proportions and anchor the opposite edge',
    () {
      const canvas = Size(900, 600);
      final layer = LayerModel(
        id: 'image',
        type: 'image',
        x: .3,
        y: .3,
        w: .4,
        h: .2,
      );
      for (final handle in ElementHandle.values) {
        final delta = Offset(handle.dx * 40.0, handle.dy * 30.0);
        final result = ElementGeometry.resize(layer, handle, delta, canvas);
        expect(result.w / layer.w, closeTo(result.h / layer.h, 1e-8));
        final opposite = ElementHandle.values.firstWhere(
          (h) => h.dx == -handle.dx && h.dy == -handle.dy,
        );
        expect(
          (ElementGeometry.handle(result, canvas, opposite) -
                  ElementGeometry.handle(layer, canvas, opposite))
              .distance,
          lessThan(1e-8),
        );
      }
    },
  );

  for (final ratio in [1.0, 4 / 5, 9 / 16, 16 / 9]) {
    final canvas = Size(600, 600 / ratio);
    for (final angle in [0.0, math.pi / 6, math.pi / 2, -math.pi * .73]) {
      for (final handle in ElementHandle.values) {
        test('anchored ${handle.name} at ratio $ratio and angle $angle', () {
          final start = LayerModel(
            id: 'l',
            type: 'shape',
            x: .2,
            y: .2,
            w: .3,
            h: .25,
            angle: angle,
            preserveAspect: false,
          );
          final delta = ElementGeometry.rotate(
            Offset(handle.dx * 37.0, handle.dy * 29.0),
            angle,
          );
          final result = ElementGeometry.resize(start, handle, delta, canvas);
          final opposite = ElementHandle.values.firstWhere(
            (h) => h.dx == -handle.dx && h.dy == -handle.dy,
          );
          closePoint(
            ElementGeometry.handle(result, canvas, opposite),
            ElementGeometry.handle(start, canvas, opposite),
          );
          if (handle.dx == 0) {
            expect(result.w, start.w);
          } else {
            expect(result.w, greaterThan(start.w));
          }
          if (handle.dy == 0) {
            expect(result.h, start.h);
          } else {
            expect(result.h, greaterThan(start.h));
          }
          expect(result.angle, start.angle);
          expect(result.id, start.id);
        });
      }
    }
  }
  for (final type in [
    'image',
    'frame',
    'sticker',
    'icon',
    'signature',
    'overlay',
    'template',
  ]) {
    test('$type corners preserve proportions with a freeform toggle', () {
      const canvas = Size(900, 600);
      final layer = LayerModel(id: 'l', type: type, w: .3, h: .2, angle: .7);
      final result = ElementGeometry.resize(
        layer,
        ElementHandle.bottomRight,
        const Offset(100, 55),
        canvas,
      );
      expect(result.w / result.h, closeTo(layer.w / layer.h, 1e-8));
      final free = ElementGeometry.resize(
        layer.copy()..preserveAspect = false,
        ElementHandle.bottomRight,
        const Offset(100, 55),
        canvas,
      );
      expect(free.w / free.h, isNot(closeTo(layer.w / layer.h, 1e-3)));
    });
  }
  test(
    'text box resizing preserves style and size unless scaling is selected',
    () {
      const canvas = Size(600, 600);
      final layer = LayerModel(
        id: 't',
        w: .3,
        h: .2,
        size: 40,
        font: 'Inter',
        bold: true,
        spacing: 2,
      );
      final box = ElementGeometry.resize(
        layer,
        ElementHandle.right,
        const Offset(90, 0),
        canvas,
      );
      expect(box.size, 40);
      expect(box.h, layer.h);
      expect(box.font, 'Inter');
      expect(box.bold, isTrue);
      expect(box.spacing, 2);
      final scaled = ElementGeometry.resize(
        layer.copy()..scaleText = true,
        ElementHandle.bottomRight,
        const Offset(90, 60),
        canvas,
      );
      expect(scaled.size, closeTo(60, 1e-8));
    },
  );
  test(
    'crossing the opposite edge cannot create negative or infinite geometry',
    () {
      final layer = LayerModel(id: 'l', type: 'image');
      for (final handle in ElementHandle.values) {
        final result = ElementGeometry.resize(
          layer,
          handle,
          Offset(-handle.dx * 100000.0, -handle.dy * 100000.0),
          const Size(500, 500),
        );
        expect(result.w, greaterThan(0));
        expect(result.h, greaterThan(0));
        expect(result.x.isFinite && result.y.isFinite, isTrue);
      }
    },
  );
  test(
    'rotation uses the element center, snaps gently and preserves dimensions',
    () {
      const canvas = Size(600, 400);
      final layer = LayerModel(id: 'l', x: .2, y: .2, w: .4, h: .3);
      final center = ElementGeometry.rect(layer, canvas).center;
      final result = ElementGeometry.rotation(
        layer,
        center + const Offset(0, 100),
        center + const Offset(-100, 0),
        canvas,
      );
      expect(result.angle, closeTo(math.pi / 2, 1e-8));
      closePoint(ElementGeometry.rect(result, canvas).center, center);
      expect(result.w, layer.w);
      expect(result.h, layer.h);
      final free = ElementGeometry.rotation(
        layer,
        center + const Offset(100, 0),
        center + ElementGeometry.rotate(const Offset(100, 0), .2),
        canvas,
      );
      expect(free.angle, closeTo(.2, 1e-8));
    },
  );
  test(
    'rotated hit testing follows the element rather than an unrotated box',
    () {
      const canvas = Size(600, 600);
      final layer = LayerModel(
        id: 'l',
        x: .3,
        y: .3,
        w: .5,
        h: .1,
        angle: math.pi / 2,
      );
      final center = ElementGeometry.rect(layer, canvas).center;
      expect(
        ElementGeometry.contains(layer, canvas, center + const Offset(0, 100)),
        isTrue,
      );
      expect(
        ElementGeometry.contains(layer, canvas, center + const Offset(100, 0)),
        isFalse,
      );
    },
  );
  test('locked elements reject both resizing and rotation', () {
    final layer = LayerModel(id: 'l', locked: true);
    const canvas = Size(600, 600);
    expect(
      ElementGeometry.resize(
        layer,
        ElementHandle.bottomRight,
        const Offset(50, 50),
        canvas,
      ).toJson(),
      layer.toJson(),
    );
    expect(
      ElementGeometry.rotation(
        layer,
        Offset.zero,
        const Offset(50, 50),
        canvas,
      ).toJson(),
      layer.toJson(),
    );
  });
  test(
    'crop pan and zoom stay inside the source and preserve a fixed frame',
    () {
      final covered = ImageCropGeometry.cover([0, 0, 1, 1], 2, 1);
      expect(covered, [.25, 0, .5, 1]);
      final zoomed = ImageCropGeometry.zoom(covered, 2);
      expect(zoomed, [.375, .25, .25, .5]);
      final panned = ImageCropGeometry.pan(zoomed, const Offset(10, -10));
      expect(panned, [0, .5, .25, .5]);
      final layer = LayerModel(id: 'l', type: 'frame', crop: zoomed, angle: .3);
      final restored = LayerModel.fromJson(
        jsonDecode(jsonEncode(layer.toJson())),
      );
      expect(restored.crop, zoomed);
      expect(restored.angle, .3);
      expect(restored.preserveAspect, isTrue);
      restored.crop[0] = 0;
      expect(layer.crop[0], .375);
    },
  );
  test(
    'older saved layouts get full-source crop and retain existing text auto-fit',
    () {
      final json =
          LayerModel(id: 'old', type: 'image').toJson()
            ..remove('crop')
            ..remove('preserveAspect')
            ..remove('autoFit')
            ..remove('scaleText');
      final layer = LayerModel.fromJson(json);
      expect(layer.crop, [0, 0, 1, 1]);
      expect(layer.preserveAspect, isTrue);
      expect(layer.autoFit, isTrue);
      expect(layer.scaleText, isFalse);
    },
  );
}
