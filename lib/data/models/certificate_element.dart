import 'dart:ui';

import 'crop_data.dart';

enum CertificateElementType { text, image, qr, signature }

enum TextCaseMode { none, upper, lower, title }

class CertificateElement {
  const CertificateElement({
    required this.id,
    required this.type,
    required this.template,
    required this.rect,
    this.assetPath,
    this.rotation = 0,
    this.fontFamily = 'Inter',
    this.fontSize = 34,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.caseMode = TextCaseMode.none,
    this.horizontalAlign = TextAlign.center,
    this.verticalAlign = VerticalAlign.middle,
    this.color = const Color(0xFF0A0A0A),
    this.opacity = 1,
    this.letterSpacing = 0,
    this.lineHeight = 1.2,
    this.highlightColor = const Color(0x00000000),
    this.outlineColor = const Color(0x00000000),
    this.outlineWidth = 0,
    this.shadowColor = const Color(0x00000000),
    this.shadowBlur = 0,
    this.shadowOffset = Offset.zero,
    this.autoFit = true,
    this.minFontSize = 10,
    this.locked = false,
    this.hidden = false,
    this.flipX = false,
    this.flipY = false,
    this.boxFit = 'contain',
    this.crop = const CropData(),
  });

  final String id;
  final CertificateElementType type;
  final String template;
  final Rect rect;
  final String? assetPath;
  final double rotation;
  final String fontFamily;
  final double fontSize;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool strike;
  final TextCaseMode caseMode;
  final TextAlign horizontalAlign;
  final VerticalAlign verticalAlign;
  final Color color;
  final double opacity;
  final double letterSpacing;
  final double lineHeight;
  final Color highlightColor;
  final Color outlineColor;
  final double outlineWidth;
  final Color shadowColor;
  final double shadowBlur;
  final Offset shadowOffset;
  final bool autoFit;
  final double minFontSize;
  final bool locked;
  final bool hidden;
  final bool flipX;
  final bool flipY;
  final String boxFit;
  final CropData crop;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'template': template,
    'rect': {
      'left': rect.left,
      'top': rect.top,
      'width': rect.width,
      'height': rect.height,
    },
    'assetPath': assetPath,
    'rotation': rotation,
    'fontFamily': fontFamily,
    'fontSize': fontSize,
    'bold': bold,
    'italic': italic,
    'underline': underline,
    'strike': strike,
    'caseMode': caseMode.name,
    'horizontalAlign': horizontalAlign.name,
    'verticalAlign': verticalAlign.name,
    'color': color.toARGB32(),
    'opacity': opacity,
    'letterSpacing': letterSpacing,
    'lineHeight': lineHeight,
    'highlightColor': highlightColor.toARGB32(),
    'outlineColor': outlineColor.toARGB32(),
    'outlineWidth': outlineWidth,
    'shadowColor': shadowColor.toARGB32(),
    'shadowBlur': shadowBlur,
    'shadowOffset': {'dx': shadowOffset.dx, 'dy': shadowOffset.dy},
    'autoFit': autoFit,
    'minFontSize': minFontSize,
    'locked': locked,
    'hidden': hidden,
    'flipX': flipX,
    'flipY': flipY,
    'boxFit': boxFit,
    'crop': crop.toJson(),
  };

  factory CertificateElement.fromJson(Map<String, dynamic> json) {
    final rectJson = (json['rect'] as Map?)?.cast<String, dynamic>() ?? {};
    final shadowJson =
        (json['shadowOffset'] as Map?)?.cast<String, dynamic>() ?? {};
    return CertificateElement(
      id: json['id'] as String,
      type: CertificateElementType.values.firstWhere(
        (item) => item.name == json['type'],
        orElse: () => CertificateElementType.text,
      ),
      template: json['template'] as String? ?? '',
      rect: Rect.fromLTWH(
        (rectJson['left'] as num?)?.toDouble() ?? .2,
        (rectJson['top'] as num?)?.toDouble() ?? .2,
        (rectJson['width'] as num?)?.toDouble() ?? .4,
        (rectJson['height'] as num?)?.toDouble() ?? .1,
      ),
      assetPath: json['assetPath'] as String?,
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
      fontFamily: json['fontFamily'] as String? ?? 'Inter',
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 34,
      bold: json['bold'] as bool? ?? false,
      italic: json['italic'] as bool? ?? false,
      underline: json['underline'] as bool? ?? false,
      strike: json['strike'] as bool? ?? false,
      caseMode: TextCaseMode.values.firstWhere(
        (item) => item.name == json['caseMode'],
        orElse: () => TextCaseMode.none,
      ),
      horizontalAlign: TextAlign.values.firstWhere(
        (item) => item.name == json['horizontalAlign'],
        orElse: () => TextAlign.center,
      ),
      verticalAlign: VerticalAlign.values.firstWhere(
        (item) => item.name == json['verticalAlign'],
        orElse: () => VerticalAlign.middle,
      ),
      color: Color(json['color'] as int? ?? 0xFF0A0A0A),
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1,
      letterSpacing: (json['letterSpacing'] as num?)?.toDouble() ?? 0,
      lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 1.2,
      highlightColor: Color(json['highlightColor'] as int? ?? 0x00000000),
      outlineColor: Color(json['outlineColor'] as int? ?? 0x00000000),
      outlineWidth: (json['outlineWidth'] as num?)?.toDouble() ?? 0,
      shadowColor: Color(json['shadowColor'] as int? ?? 0x00000000),
      shadowBlur: (json['shadowBlur'] as num?)?.toDouble() ?? 0,
      shadowOffset: Offset(
        (shadowJson['dx'] as num?)?.toDouble() ?? 0,
        (shadowJson['dy'] as num?)?.toDouble() ?? 0,
      ),
      autoFit: json['autoFit'] as bool? ?? true,
      minFontSize: (json['minFontSize'] as num?)?.toDouble() ?? 10,
      locked: json['locked'] as bool? ?? false,
      hidden: json['hidden'] as bool? ?? false,
      flipX: json['flipX'] as bool? ?? false,
      flipY: json['flipY'] as bool? ?? false,
      boxFit: json['boxFit'] as String? ?? 'contain',
      crop: CropData.fromJson(
        (json['crop'] as Map?)?.cast<String, dynamic>() ?? {},
      ),
    );
  }

  CertificateElement copyWith({
    String? id,
    String? template,
    Rect? rect,
    String? assetPath,
    double? rotation,
    String? fontFamily,
    double? fontSize,
    bool? bold,
    bool? italic,
    bool? underline,
    bool? strike,
    TextCaseMode? caseMode,
    TextAlign? horizontalAlign,
    VerticalAlign? verticalAlign,
    Color? color,
    double? opacity,
    double? letterSpacing,
    double? lineHeight,
    Color? highlightColor,
    Color? outlineColor,
    double? outlineWidth,
    Color? shadowColor,
    double? shadowBlur,
    Offset? shadowOffset,
    bool? autoFit,
    double? minFontSize,
    bool? locked,
    bool? hidden,
    bool? flipX,
    bool? flipY,
    String? boxFit,
    CropData? crop,
  }) {
    return CertificateElement(
      id: id ?? this.id,
      type: type,
      template: template ?? this.template,
      rect: rect ?? this.rect,
      assetPath: assetPath ?? this.assetPath,
      rotation: rotation ?? this.rotation,
      fontFamily: fontFamily ?? this.fontFamily,
      fontSize: fontSize ?? this.fontSize,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
      strike: strike ?? this.strike,
      caseMode: caseMode ?? this.caseMode,
      horizontalAlign: horizontalAlign ?? this.horizontalAlign,
      verticalAlign: verticalAlign ?? this.verticalAlign,
      color: color ?? this.color,
      opacity: opacity ?? this.opacity,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      lineHeight: lineHeight ?? this.lineHeight,
      highlightColor: highlightColor ?? this.highlightColor,
      outlineColor: outlineColor ?? this.outlineColor,
      outlineWidth: outlineWidth ?? this.outlineWidth,
      shadowColor: shadowColor ?? this.shadowColor,
      shadowBlur: shadowBlur ?? this.shadowBlur,
      shadowOffset: shadowOffset ?? this.shadowOffset,
      autoFit: autoFit ?? this.autoFit,
      minFontSize: minFontSize ?? this.minFontSize,
      locked: locked ?? this.locked,
      hidden: hidden ?? this.hidden,
      flipX: flipX ?? this.flipX,
      flipY: flipY ?? this.flipY,
      boxFit: boxFit ?? this.boxFit,
      crop: crop ?? this.crop,
    );
  }
}

enum VerticalAlign { top, middle, bottom }
