import 'dart:convert';

typedef Json = Map<String, dynamic>;
String newId() => DateTime.now().microsecondsSinceEpoch.toString();
T clone<T>(T object, T Function(Json) fromJson) =>
    fromJson(jsonDecode(jsonEncode(object)) as Json);

class Recipient {
  Recipient({required this.id, required this.cells, this.enabled = true});
  String id;
  Map<String, String> cells;
  bool enabled;
  Json toJson() => {'id': id, 'cells': cells, 'enabled': enabled};
  factory Recipient.fromJson(Json j) => Recipient(
    id: j['id'],
    cells: Map<String, String>.from(j['cells']),
    enabled: j['enabled'] ?? true,
  );
}

class BackgroundAsset {
  BackgroundAsset({
    required this.id,
    required this.path,
    this.width = 1200,
    this.height = 850,
    this.name = '',
    this.crop = const [0, 0, 1, 1],
  });
  String id, path, name;
  double width, height;
  List<double> crop;
  Json toJson() => {
    'id': id,
    'path': path,
    'width': width,
    'height': height,
    'name': name,
    'crop': crop,
  };
  factory BackgroundAsset.fromJson(Json j) => BackgroundAsset(
    id: j['id'],
    path: j['path'],
    name: j['name'] ?? '',
    width: (j['width'] as num).toDouble(),
    height: (j['height'] as num).toDouble(),
    crop: (j['crop'] as List).map((e) => (e as num).toDouble()).toList(),
  );
}

class LayerModel {
  LayerModel({
    required this.id,
    this.type = 'text',
    this.text = 'Your text',
    this.x = .18,
    this.y = .4,
    this.w = .64,
    this.h = .13,
    this.angle = 0,
    this.size = 36,
    this.minSize = 8,
    this.color = 0xff111b21,
    this.opacity = 1,
    this.font = 'Inter',
    this.path = '',
    this.locked = false,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.align = 'center',
    this.spacing = 0,
    this.lineHeight = 1.2,
    this.shadow = false,
    this.flipX = false,
    this.flipY = false,
    this.fit = 'contain',
    this.column = '',
    this.textCase = 'none',
  });
  String id, type, text, font, path, align, fit, column, textCase;
  double x, y, w, h, angle, size, minSize, opacity, spacing, lineHeight;
  int color;
  bool locked, bold, italic, underline, shadow, flipX, flipY;
  Json toJson() => {
    'id': id,
    'type': type,
    'text': text,
    'x': x,
    'y': y,
    'w': w,
    'h': h,
    'angle': angle,
    'size': size,
    'minSize': minSize,
    'color': color,
    'opacity': opacity,
    'font': font,
    'path': path,
    'locked': locked,
    'bold': bold,
    'italic': italic,
    'underline': underline,
    'align': align,
    'spacing': spacing,
    'lineHeight': lineHeight,
    'shadow': shadow,
    'flipX': flipX,
    'flipY': flipY,
    'fit': fit,
    'column': column,
    'textCase': textCase,
  };
  factory LayerModel.fromJson(Json j) {
    final l = LayerModel(id: j['id']);
    l.type = j['type'] ?? 'text';
    l.text = j['text'] ?? '';
    l.font = j['font'] ?? 'Inter';
    l.path = j['path'] ?? '';
    l.align = j['align'] ?? 'center';
    l.fit = j['fit'] ?? 'contain';
    l.column = j['column'] ?? '';
    l.textCase = j['textCase'] ?? 'none';
    l.x = (j['x'] as num).toDouble();
    l.y = (j['y'] as num).toDouble();
    l.w = (j['w'] as num).toDouble();
    l.h = (j['h'] as num).toDouble();
    l.angle = (j['angle'] as num? ?? 0).toDouble();
    l.size = (j['size'] as num? ?? 36).toDouble();
    l.minSize = (j['minSize'] as num? ?? 8).toDouble();
    l.opacity = (j['opacity'] as num? ?? 1).toDouble();
    l.spacing = (j['spacing'] as num? ?? 0).toDouble();
    l.lineHeight = (j['lineHeight'] as num? ?? 1.2).toDouble();
    l.color = j['color'] ?? 0xff111b21;
    l.locked = j['locked'] ?? false;
    l.bold = j['bold'] ?? false;
    l.italic = j['italic'] ?? false;
    l.underline = j['underline'] ?? false;
    l.shadow = j['shadow'] ?? false;
    l.flipX = j['flipX'] ?? false;
    l.flipY = j['flipY'] ?? false;
    return l;
  }
  LayerModel copy() => LayerModel.fromJson(toJson());
}

class Project {
  Project({required this.id, required this.name});
  String id, name;
  DateTime edited = DateTime.now();
  DateTime? trashed;
  int step = 0, completed = 0;
  double ratio = 1.414;
  String pairing = 'one', matchColumn = '', sourceName = '';
  List<BackgroundAsset> images = [];
  List<String> headers = [];
  List<Recipient> rows = [];
  List<LayerModel> layers = [];
  // Recipient ID -> layer ID -> changed properties (or deletion tombstone).
  Map<String, Map<String, Json>> overrides = {};
  List<String> ignoredIssues = [];
  List<Recipient> get activeRows => rows.where((r) => r.enabled).toList();
  Json toJson() => {
    'id': id,
    'name': name,
    'edited': edited.toIso8601String(),
    'trashed': trashed?.toIso8601String(),
    'step': step,
    'completed': completed,
    'ratio': ratio,
    'pairing': pairing,
    'matchColumn': matchColumn,
    'sourceName': sourceName,
    'images': images.map((e) => e.toJson()).toList(),
    'headers': headers,
    'rows': rows.map((e) => e.toJson()).toList(),
    'layers': layers.map((e) => e.toJson()).toList(),
    'overrides': overrides,
    'ignoredIssues': ignoredIssues,
  };
  factory Project.fromJson(Json j) {
    final p = Project(id: j['id'], name: j['name']);
    p.edited = DateTime.parse(j['edited']);
    p.trashed = DateTime.tryParse(j['trashed'] ?? '');
    p.step = j['step'] ?? 0;
    p.completed = j['completed'] ?? 0;
    p.ratio = (j['ratio'] as num? ?? 1.414).toDouble();
    p.pairing = j['pairing'] ?? 'one';
    p.matchColumn = j['matchColumn'] ?? '';
    p.sourceName = j['sourceName'] ?? '';
    p.images =
        (j['images'] as List? ?? [])
            .map((e) => BackgroundAsset.fromJson(Map<String, dynamic>.from(e)))
            .toList();
    p.headers = List<String>.from(j['headers'] ?? []);
    p.rows =
        (j['rows'] as List? ?? [])
            .map((e) => Recipient.fromJson(Map<String, dynamic>.from(e)))
            .toList();
    p.layers =
        (j['layers'] as List? ?? [])
            .map((e) => LayerModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
    p.overrides = (j['overrides'] as Map? ?? {}).map(
      (k, v) => MapEntry(
        k.toString(),
        (v as Map).map(
          (lk, lv) => MapEntry(lk.toString(), Map<String, dynamic>.from(lv)),
        ),
      ),
    );
    p.ignoredIssues = List<String>.from(j['ignoredIssues'] ?? []);
    return p;
  }
  List<LayerModel> layersFor(String? recipient) {
    final diff = overrides[recipient] ?? {};
    final result = <LayerModel>[];
    for (final l in layers) {
      final d = diff[l.id] ?? {};
      if (d['_deleted'] != true) {
        result.add(LayerModel.fromJson({...l.toJson(), ...d}));
      }
    }
    for (final e in diff.entries) {
      if (e.key != '__order__' &&
          !layers.any((l) => l.id == e.key) &&
          e.value['_deleted'] != true) {
        result.add(LayerModel.fromJson(e.value));
      }
    }
    final order = List<String>.from(diff['__order__']?['ids'] ?? []);
    if (order.isNotEmpty) {
      final indexed = {for (var i = 0; i < result.length; i++) result[i].id: i};
      result.sort((a, b) {
        int rank(LayerModel l) =>
            order.contains(l.id)
                ? order.indexOf(l.id)
                : order.length + indexed[l.id]!;
        return rank(a).compareTo(rank(b));
      });
    }
    return result;
  }

  void changeLayer(LayerModel layer, String? recipient) {
    if (recipient == null) {
      final i = layers.indexWhere((e) => e.id == layer.id);
      if (i < 0) {
        layers.add(layer.copy());
      } else {
        layers[i] = layer.copy();
      }
      return;
    }
    final master = layers.where((e) => e.id == layer.id).firstOrNull;
    final value = layer.toJson();
    final diff =
        master == null
            ? value
            : Map<String, dynamic>.fromEntries(
              value.entries.where((e) => master.toJson()[e.key] != e.value),
            );
    if (diff.isEmpty) {
      overrides[recipient]?.remove(layer.id);
      if (overrides[recipient]?.isEmpty == true) {
        overrides.remove(recipient);
      }
    } else {
      (overrides[recipient] ??= {})[layer.id] = diff;
    }
  }

  void deleteLayer(String id, String? recipient) {
    if (recipient == null) {
      layers.removeWhere((e) => e.id == id);
      for (final d in overrides.values) {
        d.remove(id);
      }
    } else {
      (overrides[recipient] ??= {})[id] = {'_deleted': true};
    }
  }
}
