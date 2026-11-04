import 'dart:async';
import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import '../../domain/entities/project.dart';
import '../../data/repositories/project_repository.dart';
import '../../core/utils/feedback.dart';
import '../ads/ads_service.dart';

class ProjectFlowController extends GetxController with WidgetsBindingObserver {
  final repository = Get.find<ProjectRepository>();
  final project = Rxn<Project>();
  final revision = 0.obs, page = 0.obs;
  final pageOnly = false.obs;
  final outputAction = false.obs;
  final _adTransition = false.obs;
  bool get navigationLocked =>
      exporting.value || outputAction.value || _adTransition.value;
  final exporting = false.obs, exportDone = 0.obs, exportTotal = 0.obs;
  final exportStage = 'Preparing export…'.obs;
  void Function()? cancelExport;
  final selectedPages = <String>{}.obs;
  Timer? _timer;
  bool _dirty = false;
  bool get hasUnsavedChanges => _dirty;
  Future<void> _writes = Future.value();
  final _undo = <String>[], _redo = <String>[];
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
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
    final recipientId = recipient?.id;
    edit();
    _reconcileRecipients(recipientId);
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
    _writes = _writes.then((_) => repository.save(value)).catchError((
      Object e,
    ) {
      if (project.value?.id == value.id) {
        _dirty = true;
      }
      notice('Could not save: $e');
    });
    return _writes;
  }

  void undo() {
    if (_undo.isEmpty) {
      return;
    }
    _redo.add(jsonEncode(p.toJson()));
    _restore(_undo.removeLast());
  }

  void redo() {
    if (_redo.isEmpty) {
      return;
    }
    _undo.add(jsonEncode(p.toJson()));
    _restore(_redo.removeLast());
  }

  void _reconcileRecipients(String? current) {
    final rows = p.activeRows;
    final ids = rows.map((row) => row.id).toSet();
    selectedPages.removeWhere((id) => !ids.contains(id));
    final index = rows.indexWhere((row) => row.id == current);
    page.value =
        rows.isEmpty
            ? 0
            : index >= 0
            ? index
            : page.value.clamp(0, rows.length - 1);
    if (rows.isEmpty) pageOnly.value = false;
  }

  void _restore(String source) {
    final step = p.step, completed = p.completed, current = recipient?.id;
    final restored = Project.fromJson(jsonDecode(source));
    // History restores document content, while navigation stays on this screen.
    restored.step = step;
    restored.completed = completed;
    project.value = restored;
    _reconcileRecipients(current);
    touched();
  }

  void go(int step, {Object? arguments}) {
    if (step < 0 || step > 4 || navigationLocked) return;
    if (Get.isRegistered<AdsService>()) {
      final ads = Get.find<AdsService>();
      final keyboard = WidgetsBinding.instance.platformDispatcher.views.any(
        (v) => v.viewInsets.bottom > 0,
      );
      if (ads.qualifies(
        p.step,
        step,
        keyboard: keyboard,
        busy: exporting.value || outputAction.value,
      )) {
        final original = project.value;
        _adTransition.value = true;
        unawaited(() async {
          try {
            await ads.beforeNavigation();
          } catch (_) {
            // Ad delivery must never block the requested navigation.
          } finally {
            _adTransition.value = false;
            if (!isClosed && identical(project.value, original)) {
              _navigate(step, arguments);
            }
          }
        }());
        return;
      }
    }
    _navigate(step, arguments);
  }

  void _navigate(int step, Object? arguments) {
    p.step = step;
    p.completed = step > p.completed ? step : p.completed;
    touched();
    Get.offNamed(
      ['/images', '/data', '/editor', '/preview', '/export'][step],
      arguments: arguments,
    );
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
