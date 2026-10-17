import 'dart:io';

import 'package:flutter/services.dart';

class FontManager {
  FontManager._();

  static const latinFonts = <String>[
    'Inter',
    'Roboto',
    'Montserrat',
    'Playfair Display',
    'Cinzel',
    'Merriweather',
    'Great Vibes',
    'Pacifico',
    'Oswald',
  ];

  static const indianFonts = <String>[
    'Noto Sans Tamil',
    'Noto Sans Devanagari',
    'Noto Sans Telugu',
    'Noto Sans Kannada',
    'Noto Sans Malayalam',
    'Noto Sans Bengali',
    'Noto Sans Gujarati',
    'Noto Sans Gurmukhi',
  ];

  static List<String> get bundledFonts => [...latinFonts, ...indianFonts];

  static Future<String> loadCustomFont(File fontFile) async {
    final family = fontFile.uri.pathSegments.last.split('.').first;
    final loader = FontLoader(family);
    final bytes = await fontFile.readAsBytes();
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    await loader.load();
    return family;
  }
}
