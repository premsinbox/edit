import 'dart:io';
import 'package:flutter/services.dart';

class PrintService {
  static const channel = MethodChannel('com.widgettree.bulkimage/printing');
  Future<void> printPdf(
    String path, {
    required double widthMm,
    required double heightMm,
  }) async {
    if (!await File(path).exists()) {
      throw const FileSystemException('Export a PDF before printing.');
    }
    await channel.invokeMethod<void>('printPdf', {
      'path': path,
      'widthMm': widthMm,
      'heightMm': heightMm,
    });
  }
}
