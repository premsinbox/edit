import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

class ExportShareTarget {
  const ExportShareTarget({required this.id, required this.label, this.icon});
  final String id, label;
  final Uint8List? icon;
  factory ExportShareTarget.fromMap(Map<dynamic, dynamic> value) =>
      ExportShareTarget(
        id: value['package'] as String,
        label: value['label'] as String,
        icon: value['icon'] as Uint8List?,
      );
}

class ExportShareService {
  ExportShareService({TargetPlatform? platform})
    : platform = platform ?? defaultTargetPlatform;
  final TargetPlatform platform;
  static const channel = MethodChannel(
    'com.widgettree.bulkimage/export_sharing',
  );

  static String mime(String path) => switch (path
      .split('.')
      .last
      .toLowerCase()) {
    'png' => 'image/png',
    'svg' => 'image/svg+xml',
    'jpg' || 'jpeg' => 'image/jpeg',
    'pdf' => 'application/pdf',
    'zip' => 'application/zip',
    _ => 'application/octet-stream',
  };
  Future<void> validate(List<String> paths) async {
    if (paths.isEmpty) {
      throw const FileSystemException('No output files are available');
    }
    for (final path in paths) {
      final file = File(path);
      if (!await file.exists() || await file.length() == 0) {
        throw const FileSystemException(
          'An output file is missing. Export it again.',
        );
      }
    }
  }

  Future<List<ExportShareTarget>> targets(List<String> paths) async {
    if (platform != TargetPlatform.android || paths.isEmpty) return [];
    try {
      final values = await channel.invokeListMethod<dynamic>('targets', {
        'paths': paths,
      });
      return (values ?? [])
          .map((v) => ExportShareTarget.fromMap(v as Map))
          .toList();
    } on MissingPluginException {
      return [];
    } on PlatformException {
      return [];
    }
  }

  Future<void> share(
    List<String> paths, {
    ExportShareTarget? target,
    Rect? origin,
  }) async {
    await validate(paths);
    if (target != null && platform == TargetPlatform.android) {
      await channel.invokeMethod<void>('share', {
        'paths': paths,
        'package': target.id,
      });
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: paths.map((path) => XFile(path, mimeType: mime(path))).toList(),
        sharePositionOrigin: origin,
      ),
    );
  }
}
