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
