import 'dart:ui';

import '../../core/constants/app_constants.dart';
import 'background_image_model.dart';
import 'certificate_element.dart';
import 'certificate_row.dart';

enum BackgroundPairingMode { orderRepeating, oneForAll, byColumn }

class CertificateProject {
  const CertificateProject({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    required this.backgrounds,
    required this.rows,
    required this.masterElements,
    required this.pageOverrides,
    this.pageBackgroundOverrides = const {},
    this.pageSize = AppConstants.pageSize,
    this.pairingMode = BackgroundPairingMode.oneForAll,
    this.pairingColumn = 'Bg',
    this.isTemplate = false,
    this.trashedAt,
  });

  factory CertificateProject.empty({String? name}) {
    final now = DateTime.now();
    return CertificateProject(
      id: now.microsecondsSinceEpoch.toString(),
      name: name ?? 'Untitled image project',
      createdAt: now,
      updatedAt: now,
      backgrounds: const [],
      rows: const [],
      masterElements: const [],
      pageOverrides: const {},
    );
  }

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<BackgroundImageModel> backgrounds;
  final List<CertificateRow> rows;
  final List<CertificateElement> masterElements;
  final Map<int, Map<String, CertificateElement>> pageOverrides;
  final Map<int, BackgroundImageModel> pageBackgroundOverrides;
  final Size pageSize;
  final BackgroundPairingMode pairingMode;
  final String pairingColumn;
  final bool isTemplate;
  final DateTime? trashedAt;

  List<CertificateRow> get activeRows =>
      rows.where((item) => !item.skipped).toList(growable: false);

  Map<String, dynamic> toProjectJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'backgrounds': backgrounds.map((item) => item.toJson()).toList(),
    'masterElements': masterElements.map((item) => item.toJson()).toList(),
    'pageOverrides': pageOverrides.map(
      (key, value) => MapEntry(
        key.toString(),
        value.map((k, v) => MapEntry(k, v.toJson())),
      ),
    ),
    'pageBackgroundOverrides': pageBackgroundOverrides.map(
      (page, background) => MapEntry(page.toString(), background.toJson()),
    ),
    'pageSize': {'width': pageSize.width, 'height': pageSize.height},
    'pairingMode': pairingMode.name,
    'pairingColumn': pairingColumn,
    'isTemplate': isTemplate,
    'trashedAt': trashedAt?.toIso8601String(),
  };

  Map<String, dynamic> toDataJson() => {
    'rows': rows.map((item) => item.toJson()).toList(),
  };

  factory CertificateProject.fromJson({
    required Map<String, dynamic> projectJson,
    required Map<String, dynamic> dataJson,
  }) {
    final pageSizeJson =
        (projectJson['pageSize'] as Map?)?.cast<String, dynamic>() ?? {};
    final overridesJson =
        (projectJson['pageOverrides'] as Map?)?.cast<String, dynamic>() ?? {};
    return CertificateProject(
      id: projectJson['id'] as String,
      name: projectJson['name'] as String? ?? 'Untitled project',
      createdAt:
          DateTime.tryParse(projectJson['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse(projectJson['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      backgrounds:
          ((projectJson['backgrounds'] as List?) ?? [])
              .whereType<Map>()
              .map((item) => BackgroundImageModel.fromJson(item.cast()))
              .toList(),
      rows:
          ((dataJson['rows'] as List?) ?? [])
              .whereType<Map>()
              .map((item) => CertificateRow.fromJson(item.cast()))
              .toList(),
      masterElements:
          ((projectJson['masterElements'] as List?) ?? [])
              .whereType<Map>()
              .map((item) => CertificateElement.fromJson(item.cast()))
              .toList(),
      pageOverrides: overridesJson.map((key, value) {
        final items = ((value as Map?) ?? {}).map(
          (itemKey, itemValue) => MapEntry(
            itemKey.toString(),
            CertificateElement.fromJson(
              (itemValue as Map).cast<String, dynamic>(),
            ),
          ),
        );
        return MapEntry(int.tryParse(key) ?? 0, items);
      }),
      pageBackgroundOverrides:
          ((projectJson['pageBackgroundOverrides'] as Map?) ?? {}).map(
            (page, background) => MapEntry(
              int.parse(page.toString()),
              BackgroundImageModel.fromJson(
                (background as Map).cast<String, dynamic>(),
              ),
            ),
          ),
      pageSize: Size(
        (pageSizeJson['width'] as num?)?.toDouble() ?? AppConstants.pageWidth,
        (pageSizeJson['height'] as num?)?.toDouble() ?? AppConstants.pageHeight,
      ),
      pairingMode: BackgroundPairingMode.values.firstWhere(
        (item) => item.name == projectJson['pairingMode'],
        orElse: () => BackgroundPairingMode.orderRepeating,
      ),
      pairingColumn: projectJson['pairingColumn'] as String? ?? 'Bg',
      isTemplate: projectJson['isTemplate'] as bool? ?? false,
      trashedAt: DateTime.tryParse(projectJson['trashedAt'] as String? ?? ''),
    );
  }

  CertificateProject copyWith({
    String? name,
    DateTime? updatedAt,
    List<BackgroundImageModel>? backgrounds,
    List<CertificateRow>? rows,
    List<CertificateElement>? masterElements,
    Map<int, Map<String, CertificateElement>>? pageOverrides,
    Map<int, BackgroundImageModel>? pageBackgroundOverrides,
    Size? pageSize,
    BackgroundPairingMode? pairingMode,
    String? pairingColumn,
    bool? isTemplate,
    DateTime? trashedAt,
    bool clearTrash = false,
  }) {
    return CertificateProject(
      id: id,
      name: name ?? this.name,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      backgrounds: backgrounds ?? this.backgrounds,
      rows: rows ?? this.rows,
      masterElements: masterElements ?? this.masterElements,
      pageOverrides: pageOverrides ?? this.pageOverrides,
      pageBackgroundOverrides:
          pageBackgroundOverrides ?? this.pageBackgroundOverrides,
      pageSize: pageSize ?? this.pageSize,
      pairingMode: pairingMode ?? this.pairingMode,
      pairingColumn: pairingColumn ?? this.pairingColumn,
      isTemplate: isTemplate ?? this.isTemplate,
      trashedAt: clearTrash ? null : trashedAt ?? this.trashedAt,
    );
  }

  static CertificateProject sample() {
    final now = DateTime.now();
    return CertificateProject(
      id: now.microsecondsSinceEpoch.toString(),
      name: 'Workshop certificates',
      createdAt: now,
      updatedAt: now,
      backgrounds: const [
        BackgroundImageModel(id: 'bg_gold', name: 'Classic gold'),
        BackgroundImageModel(id: 'bg_blue', name: 'Cool blue'),
        BackgroundImageModel(id: 'bg_green', name: 'Soft green'),
      ],
      rows: const [
        CertificateRow(
          values: {
            'Name': 'Priya Sharma',
            'CertID': 'WS-001',
            'Date': '2026-10-01',
            'Course': 'Flutter basics',
            'Bg': '1',
          },
        ),
        CertificateRow(
          values: {
            'Name': 'தமிழ்செல்வி இளங்கோ',
            'CertID': 'WS-002',
            'Date': '2026-10-02',
            'Course': 'Flutter basics',
            'Bg': '2',
          },
        ),
        CertificateRow(
          values: {
            'Name': 'अनिल कुमार',
            'CertID': 'WS-003',
            'Date': '2026-10-03',
            'Course': 'Dart essentials',
            'Bg': '3',
          },
        ),
      ],
      masterElements: [
        CertificateElement(
          id: 'title',
          type: CertificateElementType.text,
          template: 'Certificate of achievement',
          rect: const Rect.fromLTWH(.16, .16, .68, .1),
          fontFamily: 'Playfair Display',
          fontSize: 48,
          bold: true,
          color: const Color(0xFF7A5C1E),
        ),
        CertificateElement(
          id: 'lead',
          type: CertificateElementType.text,
          template: 'This is proudly presented to',
          rect: const Rect.fromLTWH(.26, .31, .48, .06),
          fontSize: 22,
          italic: true,
          color: const Color(0xFF525252),
        ),
        CertificateElement(
          id: 'name',
          type: CertificateElementType.text,
          template: '{Name}',
          rect: const Rect.fromLTWH(.12, .42, .76, .16),
          fontFamily: 'Great Vibes',
          fontSize: 72,
        ),
        CertificateElement(
          id: 'course',
          type: CertificateElementType.text,
          template: 'for completing {Course}',
          rect: const Rect.fromLTWH(.18, .62, .64, .08),
          fontSize: 26,
        ),
        CertificateElement(
          id: 'date',
          type: CertificateElementType.text,
          template: '{Date|dd MMM yyyy}',
          rect: const Rect.fromLTWH(.14, .8, .28, .06),
          fontSize: 20,
        ),
        CertificateElement(
          id: 'qr',
          type: CertificateElementType.qr,
          template: 'https://site/verify/{CertID}',
          rect: const Rect.fromLTWH(.82, .72, .1, .14),
        ),
      ],
      pageOverrides: const {},
    );
  }
}
