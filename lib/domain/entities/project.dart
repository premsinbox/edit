import 'dart:convert';
import 'dart:math';
import 'code_options.dart';
export 'code_options.dart';

typedef Json = Map<String, dynamic>;
final _idRandom = Random.secure();
String newId() =>
    List.generate(
      16,
      (_) => _idRandom.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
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
    this.cropMode = 'Original',
  });
  String id, path, name, cropMode;
  double width, height;
  List<double> crop;
  Json toJson() => {
    'id': id,
    'path': path,
    'width': width,
    'height': height,
    'name': name,
    'crop': crop,
    'cropMode': cropMode,
  };
  factory BackgroundAsset.fromJson(Json j) => BackgroundAsset(
    id: j['id'],
    path: j['path'],
    name: j['name'] ?? '',
    cropMode:
        j['cropMode'] ??
        ((j['crop'] as List?)?.toString().replaceAll('.0', '') == '[0, 0, 1, 1]'
            ? 'Original'
            : 'Custom'),
    width: (j['width'] as num).toDouble(),
    height: (j['height'] as num).toDouble(),
    crop: (j['crop'] as List).map((e) => (e as num).toDouble()).toList(),
  );
}

class LayerModel {
  LayerModel({
    required this.id,
    this.type = 'text',
    this.text = 'Your Text',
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
    this.strike = false,
    this.wordSpacing = 0,
    this.align = 'center',
    this.spacing = 0,
    this.lineHeight = 1.2,
    this.shadow = false,
    this.flipX = false,
    this.flipY = false,
    this.fit = 'contain',
    this.column = '',
    this.textCase = 'none',
    bool? preserveAspect,
    this.scaleText = false,
    this.autoFit = false,
    this.tightText = true,
    this.pattern = 'single',
    this.crop = const [0, 0, 1, 1],
    CodeOptions? code,
  }) : code = code ?? CodeOptions(),
       preserveAspect =
           preserveAspect ??
           const [
             'image',
             'frame',
             'signature',
             'sticker',
             'icon',
             'qr',
             'overlay',
             'template',
           ].contains(type);
  CodeOptions code;
  bool get isCode => type == 'qr' || type == 'barcode';
  bool preserveAspect, scaleText, autoFit;
  bool tightText;
  String pattern;
  bool strike;
  double wordSpacing;
  List<double> crop;
  bool get isArtwork =>
      !const ['text', 'qr', 'barcode', 'shape', 'watermark'].contains(type);
  String id, type, text, font, path, align, fit, column, textCase;
  double x, y, w, h, angle, size, minSize, opacity, spacing, lineHeight;
  int color;
  bool locked, bold, italic, underline, shadow, flipX, flipY;
  Json toJson() => {
    'id': id,
    'type': type,
    'code': code.toJson(),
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
    'strike': strike,
    'wordSpacing': wordSpacing,
    'align': align,
    'spacing': spacing,
    'lineHeight': lineHeight,
    'shadow': shadow,
    'flipX': flipX,
    'flipY': flipY,
    'fit': fit,
    'column': column,
    'textCase': textCase,
    'preserveAspect': preserveAspect,
    'scaleText': scaleText,
    'autoFit': autoFit,
    'tightText': tightText,
    'pattern': pattern,
    'crop': crop,
  };
  factory LayerModel.fromJson(Json j) {
    final l = LayerModel(id: j['id']);
    l.type = j['type'] ?? 'text';
    l.code = CodeOptions.fromJson(
      j['code'] == null ? null : Map<String, dynamic>.from(j['code']),
    );
    l.text = j['text'] ?? '';
    l.font = j['font'] ?? 'Inter';
    l.path = j['path'] ?? '';
    l.align = j['align'] ?? 'center';
    l.fit = j['fit'] ?? 'contain';
    l.column = j['column'] ?? '';
    l.textCase = j['textCase'] ?? 'none';
    l.preserveAspect =
        j['preserveAspect'] ??
        const [
          'image',
          'frame',
          'signature',
          'sticker',
          'icon',
          'qr',
          'overlay',
          'template',
        ].contains(l.type);
    l.scaleText = j['scaleText'] ?? false;
    l.autoFit = j['autoFit'] ?? true;
    l.tightText = j['tightText'] ?? true;
    l.pattern = j['pattern'] ?? 'single';
    l.crop =
        (j['crop'] as List? ?? [0, 0, 1, 1])
            .map((e) => (e as num).toDouble())
            .toList();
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
    l.strike = j['strike'] ?? false;
    l.wordSpacing = (j['wordSpacing'] as num? ?? 0).toDouble();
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
  String generationMode = 'certificate';
  bool get isCodeGeneration => generationMode != 'certificate';
  CodeLayout codeLayout = CodeLayout();
  List<Json> generationHistory = [];
  DateTime edited = DateTime.now();
  DateTime? trashed;
  int step = 0, completed = 0;
  double ratio = 1.414;
  String pairing = 'one', matchColumn = '', sourceName = '';
  String filenameMode = 'auto', filenameColumn = '', filenameBase = '';
  Map<String, String> customFilenames = {};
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
    'generationMode': generationMode,
    'codeLayout': codeLayout.toJson(),
    'generationHistory': generationHistory,
    'edited': edited.toIso8601String(),
    'trashed': trashed?.toIso8601String(),
    'step': step,
    'completed': completed,
    'ratio': ratio,
    'pairing': pairing,
    'matchColumn': matchColumn,
    'sourceName': sourceName,
    'filenameMode': filenameMode,
    'filenameColumn': filenameColumn,
    'filenameBase': filenameBase,
    'customFilenames': customFilenames,
    'images': images.map((e) => e.toJson()).toList(),
    'headers': headers,
    'rows': rows.map((e) => e.toJson()).toList(),
    'layers': layers.map((e) => e.toJson()).toList(),
    'overrides': overrides,
    'ignoredIssues': ignoredIssues,
  };
  factory Project.fromJson(Json j) {
    final p = Project(id: j['id'], name: j['name']);
    p.generationMode =
        const ['certificate', 'qr', 'barcode'].contains(j['generationMode'])
            ? j['generationMode']
            : 'certificate';
    p.codeLayout = CodeLayout.fromJson(
      j['codeLayout'] == null
          ? null
          : Map<String, dynamic>.from(j['codeLayout']),
    );
    p.generationHistory =
        (j['generationHistory'] as List? ?? [])
            .map((v) => Map<String, dynamic>.from(v))
            .toList();
    p.edited = DateTime.parse(j['edited']);
    p.trashed = DateTime.tryParse(j['trashed'] ?? '');
    p.step = (j['step'] as num? ?? 0).toInt().clamp(0, 4);
    p.completed = (j['completed'] as num? ?? 0).toInt().clamp(p.step, 4);
    final ratio = (j['ratio'] as num? ?? 1.414).toDouble();
    p.ratio = ratio.isFinite && ratio > 0 ? ratio : 1.414;
    p.pairing = j['pairing'] ?? 'one';
    p.matchColumn = j['matchColumn'] ?? '';
    p.sourceName = j['sourceName'] ?? '';
    p.filenameMode = j['filenameMode'] ?? 'auto';
    p.filenameColumn = j['filenameColumn'] ?? '';
    p.filenameBase = j['filenameBase'] ?? '';
    p.customFilenames = Map<String, String>.from(j['customFilenames'] ?? {});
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
              value.entries.where(
                (e) =>
                    jsonEncode(master.toJson()[e.key]) != jsonEncode(e.value),
              ),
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
