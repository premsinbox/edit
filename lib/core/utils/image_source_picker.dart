import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

/// Permission requests happen inside the native picker, after a source tap.
class ImageSourcePicker {
  static Future<File?> pick({required String title}) async {
    final source = await Get.bottomSheet<String>(
      SafeArea(
        child: Material(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Get.textTheme.titleLarge),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined, size: 40),
                  title: const Text('Gallery'),
                  subtitle: const Text('Choose a photo from your device'),
                  onTap: () => Get.back(result: 'gallery'),
                ),
                if (Platform.isAndroid || Platform.isIOS)
                  ListTile(
                    leading: const Icon(Icons.photo_camera_outlined, size: 40),
                    title: const Text('Camera'),
                    subtitle: const Text(
                      'Take a photo • permission requested on tap',
                    ),
                    onTap: () => Get.back(result: 'camera'),
                  ),
                ListTile(
                  leading: const Icon(Icons.folder_open_outlined, size: 40),
                  title: const Text('Files'),
                  subtitle: const Text('Browse image files'),
                  onTap: () => Get.back(result: 'files'),
                ),
              ],
            ),
          ),
        ),
      ),
      isScrollControlled: true,
    );
    if (source == null) return null;
    try {
      if (source == 'files' || !(Platform.isAndroid || Platform.isIOS)) {
        final picked = await FilePicker.pickFile(type: FileType.image);
        return picked?.path == null ? null : File(picked!.path!);
      }
      final picked = await ImagePicker().pickImage(
        source: source == 'camera' ? ImageSource.camera : ImageSource.gallery,
      );
      return picked == null ? null : File(picked.path);
    } on PlatformException catch (error) {
      Get.snackbar(
        'Image access unavailable',
        error.code.contains('denied') || error.code.contains('restricted')
            ? 'Allow ${source == 'camera' ? 'Camera' : 'Photos'} access in device settings, then try again.'
            : 'The image picker could not open. Try Files or another source.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return null;
    }
  }
}
