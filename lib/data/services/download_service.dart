import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class DownloadService {
  DownloadService({TargetPlatform? platform})
    : platform = platform ?? defaultTargetPlatform;
  final TargetPlatform platform;
  static const channel = MethodChannel('com.widgettree.bulkimage/downloads');
  Future<void> save(List<String> files) async {
    if (platform == TargetPlatform.android) {
      await channel.invokeMethod('saveDownloads', {'paths': files});
      return;
    }
    if (platform == TargetPlatform.iOS) {
      for (final file in files) {
        final result = await FilePicker.platform.saveFile(
          fileName: p.basename(file),
          bytes: await File(file).readAsBytes(),
          dialogTitle: 'Save output',
        );
        if (result == null) throw const FileSystemException('Save cancelled');
      }
      return;
    }
    final root = await getDownloadsDirectory();
    if (root == null) {
      throw const FileSystemException('Downloads is unavailable');
    }
    await root.create(recursive: true);
    for (final file in files) {
      final name = p.basenameWithoutExtension(file), ext = p.extension(file);
      var path = p.join(root.path, '$name$ext');
      var index = 2;
      while (await File(path).exists()) {
        path = p.join(root.path, '$name ($index)$ext');
        index++;
      }
      await File(file).copy(path);
    }
  }
}
