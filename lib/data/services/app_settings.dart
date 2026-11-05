import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/utils/feedback.dart';

class AppSettings extends GetxService {
  AppSettings(this.root);
  final Directory root;
  final mode = ThemeMode.system.obs,
      exportPath = ''.obs,
      highQuality = true.obs,
      onboardingSeen = false.obs;
  Future<void> _writes = Future.value();
  File get file => File('${root.path}/settings.json');
  Future<AppSettings> load() async {
    try {
      if (await file.exists()) {
        final json = jsonDecode(await file.readAsString()) as Map;
        mode.value = ThemeMode.values.firstWhere(
          (m) => m.name == json['theme'],
          orElse: () => ThemeMode.system,
        );
        exportPath.value = json['exportPath'] ?? '';
        highQuality.value = json['highQuality'] ?? true;
        onboardingSeen.value = json['onboardingSeen'] ?? false;
      }
    } catch (_) {
      /* Keep safe defaults if an interrupted settings file cannot be read. */
    }
    return this;
  }

  Future<void> save() {
    final contents = jsonEncode({
      'theme': mode.value.name,
      'exportPath': exportPath.value,
      'highQuality': highQuality.value,
      'onboardingSeen': onboardingSeen.value,
    });
    _writes = _writes.catchError((_) {}).then((_) async {
      await root.create(recursive: true);
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(contents, flush: true);
      await temp.rename(file.path);
    });
    return _writes;
  }

  Future<void> setTheme(ThemeMode value) async {
    mode.value = value;
    Get.changeThemeMode(value);
    await persist();
  }

  Future<void> setOnboardingSeen(bool value) async {
    onboardingSeen.value = value;
    await persist();
  }

  Future<void> persist() async {
    try {
      await save();
    } catch (_) {
      notice('Settings could not be saved. Check free storage and try again.');
    }
  }
}

String uniqueProjectName(String proposed, Iterable<String> names) {
  final base = proposed.trim().replaceAll(RegExp(r'\s+'), ' ');
  final title = base.isEmpty ? 'Untitled project' : base;
  final used = names.map((n) => n.trim().toLowerCase()).toSet();
  var result = title;
  var number = 2;
  while (used.contains(result.toLowerCase())) {
    result = '$title ($number)';
    number++;
  }
  return result;
}
