import 'dart:async';
import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import '../../domain/entities/project.dart';
import '../../data/repositories/project_repository.dart';
import '../../core/utils/feedback.dart';

class ProjectFlowController extends GetxController with WidgetsBindingObserver {
  final repository = Get.find<ProjectRepository>();
  final project = Rxn<Project>();
  final revision = 0.obs, page = 0.obs;
  final pageOnly = false.obs;
  final exporting = false.obs, exportDone = 0.obs, exportTotal = 0.obs;
  void Function()? cancelExport;
  final selectedPages = <String>{}.obs;
  Timer? _timer;
  bool _dirty = false;
  Future<void> _writes = Future.value();
  final _undo = <String>[], _redo = <String>[];
  Project get p => project.value!;
  Recipient? get recipient =>
      p.activeRows.isEmpty
          ? null
          : p.activeRows[page.value.clamp(0, p.activeRows.length - 1)];
  String? get scope => pageOnly.value ? recipient?.id : null;
  List<LayerModel> get visibleLayers => p.layersFor(scope);
  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
  }

  void open(Project value) {
    _dirty = false;
    project.value = Project.fromJson(value.toJson());
    page.value = 0;
    pageOnly.value = false;
    selectedPages.clear();
    _undo.clear();
    _redo.clear();
    revision.value++;
  }

  void snapshot() {
    _undo.add(jsonEncode(p.toJson()));
    if (_undo.length > 80) {
      _undo.removeAt(0);
    }
    _redo.clear();
  }

  void change(void Function() edit, {bool history = true}) {
    if (history) {
      snapshot();
    }
    edit();
    touched();
  }

  void touched() {
    _dirty = true;
    p.edited = DateTime.now();
    revision.value++;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 450), () => flush());
  }

  Future<void> flush() {
    _timer?.cancel();
    if (project.value == null || !_dirty) {
      return _writes;
    }
    final value = Project.fromJson(p.toJson());
    _dirty = false;
    _writes = _writes.catchError((_) {}).then((_) => repository.save(value));
    return _writes.catchError((Object e) {
      if (project.value?.id == value.id) {
        _dirty = true;
      }
      notice('Could not save: $e');
    });
  }

  void undo() {
    if (_undo.isEmpty) {
      return;
    }
    _redo.add(jsonEncode(p.toJson()));
    project.value = Project.fromJson(jsonDecode(_undo.removeLast()));
    touched();
  }

  void redo() {
    if (_redo.isEmpty) {
      return;
    }
    _undo.add(jsonEncode(p.toJson()));
    project.value = Project.fromJson(jsonDecode(_redo.removeLast()));
    touched();
  }

  void go(int step) {
    p.step = step;
    p.completed = step > p.completed ? step : p.completed;
    touched();
    Get.offNamed(['/images', '/data', '/editor', '/preview', '/export'][step]);
  }

  void saveLayer(LayerModel layer, {bool history = true}) =>
      change(() => p.changeLayer(layer, scope), history: history);
  void promote(LayerModel layer) => change(() {
    p.changeLayer(layer, null);
    for (final diff in p.overrides.values) {
      diff.remove(layer.id);
    }
  });
  void promotePage(Recipient row) => change(() {
    final resolved = p.layersFor(row.id);
    final diff = p.overrides[row.id] ?? {};
    for (final entry in diff.entries.toList()) {
      if (entry.value['_deleted'] == true) {
        p.deleteLayer(entry.key, null);
      } else {
        final layer = resolved.where((l) => l.id == entry.key).firstOrNull;
        if (layer != null) {
          p.changeLayer(layer, null);
          for (final other in p.overrides.values) {
            other.remove(entry.key);
          }
        }
      }
    }
    final order = List<String>.from(diff['__order__']?['ids'] ?? []);
    if (order.isNotEmpty) {
      final index = {
        for (var i = 0; i < p.layers.length; i++) p.layers[i].id: i,
      };
      p.layers.sort((a, b) {
        int rank(LayerModel l) =>
            order.contains(l.id)
                ? order.indexOf(l.id)
                : order.length + index[l.id]!;
        return rank(a).compareTo(rank(b));
      });
      for (final other in p.overrides.values) {
        other.remove('__order__');
      }
    }
    p.overrides.remove(row.id);
  });
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(flush());
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(flush());
    super.onClose();
  }
}
