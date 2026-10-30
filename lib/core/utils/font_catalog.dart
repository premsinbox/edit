import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class FontCatalog {
  static const bundled = [
    'Inter',
    'Poppins',
    'Roboto',
    'Playfair Display',
    'Montserrat',
    'Lora',
    'Merriweather',
    'Oswald',
    'Great Vibes',
    'Dancing Script',
    'Pacifico',
    'Noto Sans Tamil',
    'Noto Serif Tamil',
    'Noto Sans Devanagari',
    'Noto Serif Devanagari',
    'Noto Sans Telugu',
    'Noto Serif Telugu',
    'Open Sans',
    'Raleway',
    'Nunito',
    'Bebas Neue',
  ];
  static final Map<String, String> imported = {};
  static Future<void> load() async {
    for (final name in bundled) {
      final loader = FontLoader(name)
        ..addFont(rootBundle.load('assets/fonts/$name.ttf'));
      await loader.load();
    }
    final dir = await fontDirectory();
    for (final file in dir.listSync().whereType<File>()) {
      if (['.ttf', '.otf'].contains(p.extension(file.path).toLowerCase())) {
        try {
          await register(file.path);
        } catch (_) {
          /* A damaged imported font must not prevent projects from opening. */
        }
      }
    }
  }

  static Future<Directory> fontDirectory() async => Directory(
    p.join(
      (await getApplicationDocumentsDirectory()).path,
      'bulk_image',
      'fonts',
    ),
  ).create(recursive: true);
  static Future<void> register(String path) async {
    final name = p.basenameWithoutExtension(path);
    final loader = FontLoader(name)
      ..addFont(File(path).readAsBytes().then((b) => ByteData.sublistView(b)));
    await loader.load();
    imported[name] = path;
  }

  static Future<String> importFont(
    String source, {
    Directory? directory,
  }) async {
    final extension = p.extension(source).toLowerCase();
    if (!['.ttf', '.otf'].contains(extension)) {
      throw const FormatException('Choose a TTF or OTF font.');
    }
    final dir = directory ?? await fontDirectory();
    await dir.create(recursive: true);
    final base = p.basenameWithoutExtension(source);
    var name = base, number = 2;
    bool used(String value) => [
      ...bundled,
      ...imported.keys,
    ].any((item) => item.toLowerCase() == value.toLowerCase());
    while (used(name) ||
        await File(p.join(dir.path, '$name$extension')).exists()) {
      name = '$base (${number++})';
    }
    final destination = File(p.join(dir.path, '$name$extension'));
    await File(source).copy(destination.path);
    try {
      await register(destination.path);
      return name;
    } catch (_) {
      await destination.delete();
      rethrow;
    }
  }

  static String category(String name) {
    if (imported.containsKey(name)) {
      return 'My fonts';
    }
    if (name.contains('Tamil')) {
      return 'Tamil';
    }
    if (name.contains('Devanagari')) {
      return 'Hindi';
    }
    if (name.contains('Telugu')) {
      return 'Telugu';
    }
    if (['Great Vibes', 'Dancing Script', 'Pacifico'].contains(name)) {
      return 'Handwriting';
    }
    if (['Playfair Display', 'Lora', 'Merriweather'].contains(name)) {
      return 'Serif';
    }
    if (['Oswald', 'Bebas Neue'].contains(name)) {
      return 'Display';
    }
    return 'Sans';
  }
}
